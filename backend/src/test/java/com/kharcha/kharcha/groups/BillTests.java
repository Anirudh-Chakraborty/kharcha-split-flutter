package com.kharcha.kharcha.groups;

import java.util.*;
import java.time.LocalDate;
import java.util.concurrent.*;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.test.context.ActiveProfiles;
import tools.jackson.databind.node.LongNode;
import com.kharcha.kharcha.dashboard.DashboardRepository;

@SpringBootTest
@ActiveProfiles("test")
class BillTests {
    @Autowired GroupService groups;
    @Autowired GroupRepository members;
    @Autowired BillService bills;
    @Autowired DashboardRepository dashboard;
    @Autowired JdbcTemplate db;

    Jwt account(UUID id) {
        UUID sid = UUID.randomUUID();
        db.update("""
            INSERT INTO app_user(id,full_name,email,password_hash,session_id,refresh_hash,refresh_until)
            VALUES (?,'Test',?,'disabled',?,?,now()+interval '1 day')
            """, id,id+"@example.org",sid,UUID.randomUUID().toString());
        return Jwt.withTokenValue("test").header("alg","HS256")
            .subject(id.toString()).claim("sid",sid.toString()).build();
    }

    Part part(UUID id,long points) { return new Part(id,LongNode.valueOf(points)); }

    @Test void exactSplits() {
        UUID a = new UUID(0,1), b = new UUID(0,2), c = new UUID(-1,0);
        var shuffled = List.of(part(c,1),part(b,1),part(a,1));
        assertEquals(Map.of(a,3334L,b,3333L,c,3333L),BillService.split(10000,true,shuffled));
        assertEquals(Map.of(a,1L,b,0L,c,0L),BillService.split(1,true,shuffled));
        assertEquals(Map.of(a,25L,b,76L),BillService.split(101,false,List.of(part(a,2500),part(b,7500))));
        assertThrows(GroupService.Denied.class,()->BillService.split(0,true,shuffled));
        assertThrows(GroupService.Denied.class,()->BillService.split(1,false,List.of(part(a,9999))));
        assertThrows(GroupService.Denied.class,()->BillService.split(1,true,List.of(part(a,1),part(a,1))));
    }

    @Test void offlineReplay() throws Exception {
        UUID a = UUID.randomUUID(), b = UUID.randomUUID(), id = UUID.randomUUID();
        Jwt owner = account(a), other = account(b);
        UUID group = groups.create(owner,"Offline").groupId();
        var input = new BillInput(id,LongNode.valueOf(0),LongNode.valueOf(101),"Test",LocalDate.now(),a,
            null,null,null,"EQUAL",List.of(part(b,1)));
        assertEquals(400,assertThrows(GroupService.Denied.class,()->bills.sync(owner,group,input)).status);
        assertEquals(403,assertThrows(GroupService.Denied.class,()->bills.sync(other,group,input)).status);
        members.add(group,b);
        var pool = Executors.newFixedThreadPool(2);
        try {
            Callable<UUID> send = () -> bills.sync(owner,group,input).get("id");
            for (var result : pool.invokeAll(List.of(send,send))) assertEquals(id,result.get());
        } finally { pool.shutdownNow(); }
        assertEquals(1,bills.read(owner,group,null).size());
        assertEquals(409,assertThrows(GroupService.Denied.class,()->bills.sync(other,group,input)).status);
        var changed = new BillInput(id,LongNode.valueOf(0),LongNode.valueOf(102),"Test",LocalDate.now(),a,
            null,null,null,"EQUAL",List.of(part(b,1)));
        assertEquals(409,assertThrows(GroupService.Denied.class,()->bills.sync(owner,group,changed)).status);
    }

    @Test void lifecycle() throws Exception {
        UUID a = UUID.randomUUID(), b = UUID.randomUUID(), id = UUID.randomUUID();
        Jwt owner = account(a), other = account(b);
        UUID group = groups.create(owner,"Bills").groupId();
        assertThrows(GroupService.Denied.class,()->bills.read(other,group,null));
        members.add(group,b);
        var zero = LongNode.valueOf(0);
        var one = LongNode.valueOf(1);
        var two = LongNode.valueOf(2);
        var input = new BillInput(id,zero,LongNode.valueOf(10000),"Test",LocalDate.now(),a,
            null,null,null,"EQUAL",List.of(part(b,1)));
        bills.write(owner,group,null,input,zero);
        assertThrows(GroupService.Denied.class,()->bills.write(owner,group,null,input,zero));
        assertTrue(dashboard.blocksExit(b,group));
        assertEquals(403,assertThrows(GroupService.Denied.class,()->bills.write(other,group,id,null,one)).status);
        var edited = new BillInput(id,one,LongNode.valueOf(5000),"Edit",LocalDate.now(),a,
            null,null,null,"EQUAL",List.of(part(b,1)));
        var pool = Executors.newFixedThreadPool(2);
        try {
            Callable<Integer> edit = () -> {
                try { bills.write(owner,group,id,edited,one); return 200; }
                catch (GroupService.Denied e) { return e.status; }
            };
            var results = pool.invokeAll(List.of(edit,edit));
            assertEquals(Set.of(200,409),Set.of(results.get(0).get(),results.get(1).get()));
        } finally { pool.shutdownNow(); }
        db.update("INSERT INTO settlement_request(id,group_id,payer_id,receiver_id,amount_paise) VALUES(?,?,?,?,5000)",
            UUID.randomUUID(),group,b,a);
        assertEquals(409,assertThrows(GroupService.Denied.class,()->bills.write(owner,group,id,null,two)).status);
        assertEquals(5000,bills.read(owner,group,id).get(0).get("amountPaise").asLong());
        db.update("UPDATE settlement_request SET status='CANCELLED',resolved_at=now() WHERE group_id=?",group);
        bills.write(owner,group,id,null,two);
        assertFalse(dashboard.blocksExit(b,group));
        assertTrue(bills.read(owner,group,null).isEmpty());
        assertEquals(3,notifications.events(b).stream().filter(e -> e.kind().startsWith("Bill")).count());
        assertEquals(3,db.queryForObject("SELECT count(*) FROM bill_revision WHERE bill_id=?",Integer.class,id));
    }
    @Autowired SettlementService payments;
    @Autowired InboxService inbox;
    @Autowired InboxRepository notifications;

    @Test void repayments() throws Exception {
        UUID a=UUID.randomUUID(), b=UUID.randomUUID(), id=UUID.randomUUID();
        Jwt owner=account(a), other=account(b);
        UUID group=groups.create(owner,"Payments").groupId();
        members.add(group,b);
        var zero=LongNode.valueOf(0);
        bills.write(owner,group,null,new BillInput(id,zero,LongNode.valueOf(101),"Tea",LocalDate.now(),a,
            null,null,null,"EQUAL",List.of(part(b,1))),zero);
        var event=notifications.events(b).stream().filter(e -> e.kind().equals("Bill created")).findFirst().orElseThrow();
        assertEquals(101L,event.amountPaise());
        assertFalse(event.seen());
        assertThrows(GroupService.Denied.class,()->inbox.read(owner,event.id(),true));
        inbox.read(other,event.id(),true);
        assertTrue(notifications.events(b).stream().allMatch(InboxRepository.Event::seen));
        inbox.remind(owner,group,b);
        assertEquals(429,assertThrows(GroupService.Denied.class,()->inbox.remind(owner,group,b)).status);
        assertThrows(GroupService.Denied.class,()->inbox.remind(other,group,a));
        var device=new Device(UUID.randomUUID().toString(),UUID.randomUUID());
        assertThrows(GroupService.Denied.class,()->inbox.register(other,device));
        inbox.profile(other,new Preferences("Other",true));
        inbox.register(other,device);
        inbox.profile(owner,new Preferences("Owner",true));
        inbox.register(owner,new Device(device.token(),UUID.randomUUID()));
        assertEquals(a,db.queryForObject("SELECT user_id FROM device_token WHERE token=?",UUID.class,device.token()));
        var partial=new Declaration(UUID.randomUUID(),a,LongNode.valueOf(51));
        var rest=new Declaration(UUID.randomUUID(),a,LongNode.valueOf(50));
        var confirm=new Decision("CONFIRMED",null);
        var cancel=new Decision("CANCELLED",null);
        var reject=new Decision("REJECTED","Missing");
        assertEquals("PENDING",payments.declare(other,group,partial));
        assertEquals("PENDING",payments.declare(other,group,partial));
        assertThrows(GroupService.Denied.class,()->payments.declare(other,group,new Declaration(UUID.randomUUID(),a,LongNode.valueOf(51))));
        assertThrows(GroupService.Denied.class,()->bills.write(owner,group,id,null,LongNode.valueOf(1)));
        assertThrows(GroupService.Denied.class,()->payments.decide(other,group,partial.id(),confirm));
        assertThrows(GroupService.Denied.class,()->payments.decide(other,group,partial.id(),reject));
        assertThrows(GroupService.Denied.class,()->payments.decide(owner,group,partial.id(),cancel));
        assertEquals(1,notifications.events(a).stream().filter(e -> e.kind().equals("Settlement pending")).count());
        var pool=Executors.newFixedThreadPool(2);
        try {
            Callable<String> action=()->payments.decide(owner,group,partial.id(),confirm);
            for(var result:pool.invokeAll(List.of(action,action))) assertEquals("CONFIRMED",result.get());
        } finally { pool.shutdownNow(); }
        payments.declare(other,group,rest);
        payments.decide(owner,group,rest.id(),reject);
        for(var decision:List.of(cancel,confirm)) {
            var next=new Declaration(UUID.randomUUID(),a,rest.amountPaise());
            payments.declare(other,group,next);
            payments.decide(decision==cancel?other:owner,group,next.id(),decision);
        }
        assertFalse(dashboard.blocksExit(b,group));
        assertTrue(payments.history(owner).toString().contains("Missing"));
        bills.write(other,group,null,new BillInput(UUID.randomUUID(),zero,LongNode.valueOf(1),"Return",LocalDate.now(),b,
            null,null,null,"EQUAL",List.of(part(a,1))),zero);
        assertTrue(dashboard.blocksExit(b,group));
        assertThrows(GroupService.Denied.class,()->payments.declare(other,group,new Declaration(rest.id(),a,LongNode.valueOf(1))));
        assertEquals("PENDING",payments.declare(owner,group,new Declaration(UUID.randomUUID(),b,LongNode.valueOf(1))));
    }
}
