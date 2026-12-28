package com.kharcha.kharcha.auth;

import java.net.URI;
import java.net.http.*;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.CompletableFuture;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import org.springframework.beans.factory.annotation.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import tools.jackson.databind.ObjectMapper;

@ActiveProfiles("test")
@SpringBootTest(webEnvironment=SpringBootTest.WebEnvironment.RANDOM_PORT)
class AuthTests {
    @Value("${local.server.port}") int port;
    @Autowired AuthService auth;
    @Autowired Users users;
    @Autowired TransactionTemplate tx;
    @Autowired JwtEncoder encoder;
    final String email = UUID.randomUUID()+"@example.org";
    final String password = UUID.randomUUID().toString();
    final HttpClient client = HttpClient.newHttpClient();
    final ObjectMapper json = new ObjectMapper();

    String request(String path, Object data, int expected) throws Exception {
        var builder = HttpRequest.newBuilder(URI.create("http://localhost:"+port+"/api/auth/"+path));
        if (data instanceof String token) builder.header("Authorization","Bearer "+token);
        else if (data != null) builder.header("Content-Type","application/json")
            .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(data)));
        var result = client.send(builder.build(),HttpResponse.BodyHandlers.ofString());
        assertEquals(expected,result.statusCode());
        return result.body();
    }

    @Test void lifecycle() throws Exception {
        request("me",null,401);
        request("register",Map.of("email","bad"),400);
        var body = Map.of("email",email,"password",password,"fullName","Example");
        assertEquals("",request("register",body,202));
        request("login",body,401);
        String code = auth.verification(email).orElseThrow();
        request("verify-email",Map.of("token",code,"password",password),204);
        request("verify-email",Map.of("token",code,"password",password),400);
        var first = json.readTree(request("login",body,200));
        request("me",first.get("accessToken").asString(),200);
        request("register",Map.of("email",email.toUpperCase(Locale.ROOT),"password",password,"fullName","X"),202);
        request("login",Map.of("email",email,"password","wrong"),401);
        var session = json.readTree(request("login",Map.of("email",email,"password",password),200));
        var refresh = Map.of("refreshToken",session.get("refreshToken").asString());
        var next = json.readTree(request("refresh",refresh,200));
        request("refresh",refresh,401);
        var last = Map.of("refreshToken",next.get("refreshToken").asString());
        request("logout",last,204);
        request("refresh",last,401);
        request("me",next.get("accessToken").asString(),401);
        assertEquals("",request("forgot-password",Map.of("email",email),202));
        assertEquals("",request("forgot-password",Map.of("email","unknown@example.org"),202));
    }

    @Test void expiredJwt() throws Exception {
        var claims = JwtClaimsSet.builder().subject(UUID.randomUUID().toString())
            .issuedAt(Instant.now().minusSeconds(120)).expiresAt(Instant.now().minusSeconds(60)).build();
        request("me",encoder.encode(JwtEncoderParameters.from(
            JwsHeader.with(MacAlgorithm.HS256).build(),claims)).getTokenValue(),401);
    }

    @Test void reset() throws Exception {
        var session = verified();
        String expired = auth.recovery(email).orElseThrow();
        tx.executeWithoutResult(s -> users.findByEmail(email).orElseThrow().resetUntil=Instant.EPOCH);
        assertThrows(AuthService.BadReset.class, () -> auth.reset(expired,password));
        String code = auth.recovery(email).orElseThrow();
        var body = Map.of("token",code,"password",password+"new");
        request("reset-password",body,204);
        request("reset-password",body,400);
        assertThrows(AuthService.Invalid.class, () -> auth.refresh(session.refreshToken()));
        assertThrows(AuthService.Invalid.class, () -> auth.login(email,password));
        auth.login(email,password+"new");
    }

    @Test void rollbackAndRace() {
        String token = verified().refreshToken();
        tx.executeWithoutResult(s -> {
            auth.logout(token);
            s.setRollbackOnly();
        });
        var a = CompletableFuture.supplyAsync(() -> rotate(token));
        var b = CompletableFuture.supplyAsync(() -> rotate(token));
        assertNotEquals(a.join(), b.join());
    }

    AuthService.Session verified() {
        auth.register(email,"User",password);
        auth.verify(auth.verification(email).orElseThrow(),password);
        return auth.login(email,password);
    }

    @Test void mailDeliveryAndExpiry() {
        auth.register(email,"User",password);
        String expired = auth.verification(email).orElseThrow();
        tx.executeWithoutResult(s -> users.findByEmail(email).orElseThrow().verificationUntil=Instant.EPOCH);
        assertThrows(AuthService.BadReset.class, () -> auth.verify(expired,password));
        var smtp = org.mockito.Mockito.mock(org.springframework.mail.MailSender.class);
        var factory = new org.springframework.beans.factory.support.DefaultListableBeanFactory();
        factory.registerSingleton("smtp",smtp);
        var mail = new RecoveryMail(factory.getBeanProvider(org.springframework.mail.MailSender.class),
            auth,"sender@example.org");
        mail.verifyUrl = "https://example.org/verify";
        mail.resetUrl = "https://example.org/reset";
        mail.send(email,true);
        mail.send(email,false);
        var messages = org.mockito.ArgumentCaptor.forClass(org.springframework.mail.SimpleMailMessage.class);
        org.mockito.Mockito.verify(smtp,org.mockito.Mockito.times(2)).send(messages.capture());
        var sent = messages.getAllValues();
        auth.verify(sent.get(0).getText().split("#token=")[1],password);
        auth.reset(sent.get(1).getText().split("#token=")[1],password+"new");
        auth.login(email,password+"new");
    }

    @Test void googleOwnership() {
        var original = verified();
        var identity = new GoogleIdentity(UUID.randomUUID().toString(), email, "Sam");
        assertThrows(AuthService.Duplicate.class, () -> auth.google(identity,null));
        assertThrows(AuthService.Invalid.class, () -> auth.google(identity,"wrong"));
        assertEquals(original.user(), auth.google(identity,password).user());
        assertEquals(original.user(), auth.google(new GoogleIdentity(identity.subject(),"changed@example.org","X"),null).user());
        var other = new GoogleIdentity(UUID.randomUUID().toString(),"g"+email,"Sam");
        auth.google(other,null);
        assertTrue(auth.recovery(other.email()).isEmpty());
        assertThrows(AuthService.Invalid.class, () -> auth.login(other.email(),password));
    }

    @Test void googleSignatureAndClaims() throws Exception {
        var key = new com.nimbusds.jose.jwk.gen.RSAKeyGenerator(2048).generate();
        var verifier = new GoogleVerifier("web", NimbusJwtDecoder.withPublicKey(key.toRSAPublicKey()).build());
        for (String failure : List.of("none","issuer","aud","expired","email","signature")) {
            var claims = new com.nimbusds.jwt.JWTClaimsSet.Builder().subject("123")
                .issuer(failure.equals("issuer") ? "invalid" : "https://accounts.google.com")
                .audience(failure.equals("aud") ? "other" : "web")
                .expirationTime(Date.from(Instant.now().plusSeconds(failure.equals("expired") ? -5 : 300)))
                .claim("email",email).claim("email_verified",!failure.equals("email")).build();
            var token = new com.nimbusds.jwt.SignedJWT(new com.nimbusds.jose.JWSHeader(
                com.nimbusds.jose.JWSAlgorithm.RS256),claims);
            token.sign(new com.nimbusds.jose.crypto.RSASSASigner(failure.equals("signature")
                ? new com.nimbusds.jose.jwk.gen.RSAKeyGenerator(2048).generate() : key));
            if (failure.equals("none")) assertEquals("123",verifier.verify(token.serialize()).subject());
            else assertThrows(AuthService.Invalid.class, () -> verifier.verify(token.serialize()));
        }
    }

    boolean rotate(String token) {
        try { auth.refresh(token); return true; }
        catch (AuthService.Invalid e) { return false; }
    }
}
