package com.kharcha.kharcha.auth;

import java.net.URI;
import java.net.http.*;
import java.util.*;
import java.util.concurrent.CompletableFuture;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import org.springframework.beans.factory.annotation.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.*;

@ActiveProfiles("test")
@SpringBootTest(webEnvironment=SpringBootTest.WebEnvironment.RANDOM_PORT)
class GroupTests {
    @Value("${local.server.port}") int port;
    @Autowired AuthService auth;
    @Autowired JdbcTemplate db;
    final HttpClient client = HttpClient.newHttpClient();
    final ObjectMapper json = new ObjectMapper();

    AuthService.Session account() {
        var email = UUID.randomUUID()+"@example.org";
        var password = UUID.randomUUID().toString();
        auth.register(email,"Member",password);
        auth.verify(auth.verification(email).orElseThrow(),password);
        return auth.login(email,password);
    }

    HttpResponse<String> send(AuthService.Session actor, String path, Object body) {
        try {
            var req = HttpRequest.newBuilder(URI.create("http://localhost:"+port+"/api/groups"+path));
            if (actor != null) req.header("Authorization","Bearer "+actor.accessToken());
            if (body != null) req.header("Content-Type","application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body)));
            return client.send(req.build(),HttpResponse.BodyHandlers.ofString());
        } catch (Exception e) { throw new IllegalStateException(e); }
    }

    JsonNode check(AuthService.Session actor, String path, Object body, int expected) {
        var result = send(actor,path,body);
        assertEquals(expected,result.statusCode());
        return expected == 204 ? null : json.readTree(result.body());
    }

    @Test void lifecycle() {
        var a = account();
        var b = account();
        var empty = Map.of();
        check(null,"",null,401);
        check(a,"",Map.of("name"," "),400);
        check(b,"/preview",Map.of("code","bad"),400);
        check(b,"/join",Map.of("code","F".repeat(20)),404);
        var group = check(a,"",Map.of("name","Trip"),200);
        assertTrue(group.get("admin").asBoolean());
        var id = UUID.fromString(group.get("groupId").asString());
        String path = "/"+id;
        var invite = Map.of("code",group.get("code").asString());
        check(b,path,null,403);
        check(b,path+"/leave",empty,403);
        assertEquals(0,check(b,"",null,200).get("groups").size());
        var preview = check(b,"/preview",invite,200);
        assertFalse(preview.has("members"));
        assertEquals(1,preview.get("memberCount").asInt());
        var first = CompletableFuture.supplyAsync(() -> send(b,"/join",invite).statusCode());
        var second = CompletableFuture.supplyAsync(() -> send(b,"/join",invite).statusCode());
        assertEquals(Set.of(200,409), Set.of(first.join(),second.join()));
        assertEquals(2,check(b,path,null,200).get("members").size());
        check(b,path+"/revoke",empty,403);
        check(b,path+"/regenerate",empty,403);
        check(a,path+"/leave",empty,409);
        check(a,path+"/revoke",empty,200);
        check(b,"/preview",invite,404);
        check(b,"/join",invite,404);
        var fresh = check(a,path+"/regenerate",empty,200).get("code").asString();
        assertNotEquals(invite.get("code"),fresh);
        var payment = UUID.randomUUID();
        db.update("INSERT INTO settlement_request(id,group_id,payer_id,receiver_id,amount_paise) VALUES (?,?,?,?,1)",
            payment,id,b.user().id(),a.user().id());
        check(b,path+"/leave",empty,409);
        db.update("UPDATE settlement_request SET status='CONFIRMED',resolved_at=now() WHERE id=?",payment);
        check(b,path+"/leave",empty,409);
        var bill = UUID.randomUUID();
        db.update("""
            INSERT INTO shared_bill(id,group_id,creator_id,payer_id,amount_paise,description,bill_date,split_method)
            VALUES (?,?,?,?,1,'Test',CURRENT_DATE,'EQUAL')
            """,bill,id,a.user().id(),a.user().id());
        db.update("INSERT INTO bill_share(group_id,bill_id,user_id,amount_paise) VALUES (?,?,?,1)",id,bill,b.user().id());
        check(b,path+"/leave",empty,204);
        check(b,path,null,403);
        assertEquals(0,check(b,"",null,200).get("groups").size());
        assertFalse(check(b,"/join",Map.of("code",fresh),200).get("admin").asBoolean());
        auth.logout(b.refreshToken());
        check(b,path,null,401);
    }
}
