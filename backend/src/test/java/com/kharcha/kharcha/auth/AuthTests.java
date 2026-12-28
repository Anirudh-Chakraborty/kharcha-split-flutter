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
        var first = json.readTree(request("register",body,201));
        request("me",first.get("accessToken").asString(),200);
        request("register",Map.of("email",email.toUpperCase(Locale.ROOT),"password",password,"fullName","X"),409);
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
        var session = auth.register(email,"User",password);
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
        String token = auth.register(email,"User",password).refreshToken();
        tx.executeWithoutResult(s -> {
            auth.logout(token);
            s.setRollbackOnly();
        });
        var a = CompletableFuture.supplyAsync(() -> rotate(token));
        var b = CompletableFuture.supplyAsync(() -> rotate(token));
        assertNotEquals(a.join(), b.join());
    }

    boolean rotate(String token) {
        try { auth.refresh(token); return true; }
        catch (AuthService.Invalid e) { return false; }
    }
}
