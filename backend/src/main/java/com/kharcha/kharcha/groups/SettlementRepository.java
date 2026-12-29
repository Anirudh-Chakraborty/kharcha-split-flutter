package com.kharcha.kharcha.groups;

import java.util.*;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
class SettlementRepository {
    private final JdbcClient db;
    SettlementRepository(JdbcClient db) { this.db = db; }

    record Payment(UUID payerId, UUID receiverId, long amountPaise, String status, String reason) {}

    Payment find(UUID group, UUID id) {
        return db.sql("select payer_id,receiver_id,amount_paise,status,reason from settlement_request where group_id=? and id=?")
            .params(group,id).query(Payment.class).optional().orElse(null);
    }

    boolean insert(UUID group, UUID actor, Declaration d, long amount) {
        return db.sql("""
            insert into settlement_request(id,group_id,payer_id,receiver_id,amount_paise)
            values(?,?,?,?,?) on conflict(id) do nothing
            """).params(d.id(),group,actor,d.receiverId(),amount).update()==1;
    }

    int resolve(UUID group, UUID id, Decision d) {
        return db.sql("""
            update settlement_request set status=?,reason=?,resolved_at=greatest(clock_timestamp(),created_at)
            where group_id=? and id=? and status='PENDING'
            """).params(d.status(),d.reason(),group,id).update();
    }

    Object history(UUID actor) {
        return db.sql("""
            select s.id,g.id as "groupId",g.name as "groupName",u.full_name as person,
              s.receiver_id=:actor as incoming,s.amount_paise as "amountPaise",s.status,s.reason,
              s.created_at as "createdAt",s.resolved_at as "resolvedAt"
            from settlement_request s join ledger_group g on g.id=s.group_id
            join group_member m on m.group_id=g.id and m.user_id=:actor and m.left_at is null
            join app_user u on u.id=case when s.receiver_id=:actor then s.payer_id else s.receiver_id end
            where :actor in (s.payer_id,s.receiver_id) order by s.created_at desc,s.id
            """).param("actor",actor).query().listOfRows();
    }

    String upi(UUID actor, String value) {
        if (value!=null) db.sql("update app_user set receiving_upi=? where id=?").params(value,actor).update();
        return db.sql("select coalesce(receiving_upi,'') from app_user where id=?").param(actor).query(String.class).single();
    }
}
