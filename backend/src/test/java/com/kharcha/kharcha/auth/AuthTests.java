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
        var builder = HttpRequest.newBuilder(URI.create("http://localhost:"+port+(path.startsWith("/") ? path : path.equals("dashboard") ? "/api/dashboard" : "/api/auth/"+path)));
        if (data instanceof String token) builder.header("Authorization","Bearer "+token);
        else if (data != null) builder.header("Content-Type","application/json")
            .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(data)));
        var result = client.send(builder.build(),HttpResponse.BodyHandlers.ofString());
        assertEquals(expected,result.statusCode());
        return result.body();
    }

    @Test void publicHealthIsReadOnly() throws Exception {
        assertEquals("OK", request("/health", null, 200));
        request("/health", Map.of(), 401);
        request("/health/details", null, 401);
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

    @Autowired org.springframework.jdbc.core.JdbcTemplate db;

    @Test void dashboardAccess() throws Exception {
        request("dashboard",null,401);
        var session = verified();
        var home = json.readTree(request("dashboard",session.accessToken(),200));
        for (String key : List.of("owePaise","owedPaise","netPaise"))
            assertEquals(0,home.get(key).asLong());
        for (String key : List.of("groups","debts","pending"))
            assertEquals(0,home.get(key).size());
        auth.logout(session.refreshToken());
        request("dashboard",session.accessToken(),401);
    }

    UUID member() {
        UUID id = UUID.randomUUID();
        db.update("insert into app_user(id,email,full_name,password_hash) values (?,?,'Member','test')",
            id,id+"@example.org");
        return id;
    }

    UUID group(UUID owner, UUID other) {
        UUID id = UUID.randomUUID();
        db.update("insert into ledger_group(id,name,creator_id) values (?,'Test',?)",id,owner);
        db.update("insert into group_member(group_id,user_id) values (?,?),(?,?)",id,owner,id,other);
        return id;
    }

    void bill(UUID group, UUID payer, UUID participant, long amount) {
        UUID id = UUID.randomUUID();
        db.update("""
            insert into shared_bill(id,group_id,creator_id,payer_id,amount_paise,description,bill_date,split_method)
            values (?,?,?,?,?,'Test',current_date,'EQUAL')
            """,id,group,payer,payer,amount);
        db.update("insert into bill_share(group_id,bill_id,user_id,amount_paise) values (?,?,?,?)",
            group,id,participant,amount);
    }

    @Test void pairBreakdown() throws Exception {
        var session = verified();
        var token = session.accessToken();
        UUID me = session.user().id(), b = member(), c = member();
        UUID group = tx.execute(t -> {
            UUID id = group(me,b);
            db.update("insert into group_member(group_id,user_id) values (?,?)",id,c);
            bill(id,b,me,50000);
            bill(id,me,b,20000);
            bill(id,me,c,3333);
            bill(id,c,b,30000);
            bill(group(me,b),me,b,100);
            return id;
        });
        String path = "/api/groups/"+group+"/balances";
        request("/api/balances",null,401);
        request(path+"/"+b,null,401);
        request(path+"/"+me,token,403);
        request(path+"/"+member(),token,403);
        request(path+"/bad",token,400);
        UUID hidden = tx.execute(t -> group(b,c));
        request("/api/groups/"+hidden+"/balances",token,403);
        request("/api/groups/"+hidden+"/balances/"+b,token,403);
        var all = json.readTree(request("/api/balances",token,200));
        assertEquals(3,all.get("debts").size());
        var summary = json.readTree(request(path,token,200));
        assertEquals(3333,summary.get("owedPaise").asLong());
        assertEquals(30000,summary.get("owePaise").asLong());
        assertEquals(-30000,json.readTree(request(path+"/"+b,token,200)).get("amountPaise").asLong());
        db.update("""
            insert into settlement_request(id,group_id,payer_id,receiver_id,amount_paise,status,resolved_at)
            values (gen_random_uuid(),?,?,?,501,'CONFIRMED',now()),
                   (gen_random_uuid(),?,?,?,700,'PENDING',null)
            """,group,me,b,group,me,b);
        var detail = json.readTree(request(path+"/"+b,token,200));
        assertEquals(-29499,detail.get("amountPaise").asLong());
        assertEquals(3,detail.get("entries").size());
        long sum = 0;
        for (var entry : detail.get("entries")) sum += entry.get("delta").asLong();
        assertEquals(-29499,sum);
        summary = json.readTree(request(path,token,200));
        assertEquals(29499,summary.get("owePaise").asLong());
        assertEquals(1,summary.get("pending").size());
    }

    @Test void dashboardSeparatesPairsAndGroups() throws Exception {
        var session = verified();
        UUID me = session.user().id();
        tx.executeWithoutResult(t -> {
            UUID other = member(), third = member();
            UUID first = group(me,other), second = group(other,me);
            bill(first,me,other,3000000001L);
            bill(first,other,me,51);
            bill(second,other,me,1200);
            bill(group(other,third),other,third,99999);
            db.update("""
                insert into settlement_request(id,group_id,payer_id,receiver_id,amount_paise,status,resolved_at)
                values (gen_random_uuid(),?,?,?,25,'CONFIRMED',now()),
                       (gen_random_uuid(),?,?,?,35,'PENDING',null)
                """,first,other,me,first,other,me);
        });
        var home = json.readTree(request("dashboard",session.accessToken(),200));
        assertEquals(2,home.get("groups").size());
        assertEquals(2,home.get("debts").size());
        assertEquals(2999999925L,home.get("owedPaise").asLong());
        assertEquals(1200,home.get("owePaise").asLong());
        assertEquals(2999998725L,home.get("netPaise").asLong());
        assertEquals(1,home.get("pending").size());
        assertTrue(home.get("pending").get(0).get("incoming").asBoolean());
    }

    @Test void nonmemberShareRollsBackBill() {
        UUID me = verified().user().id();
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class, () ->
            tx.executeWithoutResult(t -> bill(group(me,member()),me,member(),1)));
        assertEquals(0,db.queryForObject("select count(*) from shared_bill where creator_id=?",Integer.class,me));
    }
    void paymentPost(String path,String token,Object data,int status) throws Exception {
        var req=HttpRequest.newBuilder(URI.create("http://localhost:"+port+path))
            .header("Authorization","Bearer "+token).header("Content-Type","application/json")
            .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(data))).build();
        assertEquals(status,client.send(req,HttpResponse.BodyHandlers.discarding()).statusCode());
    }

    @Test void liveSettlement() throws Exception {
        var payer=verified();
        String second=UUID.randomUUID()+"@example.org";
        auth.register(second,"Receiver",password);
        auth.verify(auth.verification(second).orElseThrow(),password);
        var receiver=auth.login(second,password);
        UUID a=payer.user().id(), b=receiver.user().id();
        UUID group=tx.execute(t->{
            UUID id=group(a,b);
            bill(id,b,a,2501);
            bill(id,a,b,500);
            return id;
        });
        String path="/api/groups/"+group, token=payer.accessToken(), other=receiver.accessToken();
        paymentPost("/api/groups/receiving-upi",other,Map.of("upiId","test@bank"),200);
        assertEquals("test@bank",json.readTree(request(path+"/receiving-upi/"+b,token,200)).get("upiId").asString());
        UUID id=UUID.randomUUID();
        var body=Map.of("id",id,"receiverId",b,"amountPaise",2001);
        paymentPost(path+"/settlements",token,body,200);
        paymentPost(path+"/settlements",token,body,200);
        assertEquals(-2001,json.readTree(request(path+"/balances/"+b,token,200)).get("amountPaise").asLong());
        String action=path+"/settlements/"+id;
        var confirm=Map.of("status","CONFIRMED");
        paymentPost(action,token,confirm,403);
        paymentPost(action,other,confirm,200);
        paymentPost(action,other,confirm,200);
        assertEquals(0,json.readTree(request(path+"/balances/"+b,token,200)).get("amountPaise").asLong());
        assertEquals(1,json.readTree(request("/api/groups/settlements",token,200)).get("payments").size());
    }
}
