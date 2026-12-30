package com.kharcha.kharcha.groups;

import java.util.*;
import java.time.Instant;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
class InboxRepository {
    private final JdbcClient db;
    InboxRepository(JdbcClient db) { this.db = db; }

    record Event(UUID id, String actor, String groupName, String kind, Long amountPaise, Instant occurredAt, boolean seen) {}

    List<Event> events(UUID user) {
        return db.sql("""
            SELECT n.id,a.full_name,g.name,n.event_type,n.amount_paise,n.created_at,n.read_at IS NOT NULL
            FROM notification n JOIN app_user a ON a.id=n.actor_id JOIN ledger_group g ON g.id=n.group_id
            JOIN group_member m ON m.group_id=n.group_id AND m.user_id=n.user_id
            WHERE n.user_id=? AND m.left_at IS NULL
            ORDER BY n.created_at DESC,n.id
            """).param(user).query((r,i) -> new Event(r.getObject(1,UUID.class),r.getString(2),r.getString(3),
                r.getString(4),r.getObject(5,Long.class),r.getTimestamp(6).toInstant(),r.getBoolean(7))).list();
    }

    boolean enabled(UUID user) {
        return db.sql("SELECT push_enabled FROM app_user WHERE id=?").param(user).query(Boolean.class).single();
    }

    void save(UUID user, Preferences p) {
        db.sql("UPDATE app_user SET full_name=?,push_enabled=? WHERE id=?")
            .params(p.fullName().strip(),p.pushEnabled(),user).update();
    }

    void register(UUID user, Device d) {
        db.sql("DELETE FROM device_token WHERE user_id=?").param(user).update();
        db.sql("""
            INSERT INTO device_token(token,user_id,binding) VALUES(?,?,?)
            ON CONFLICT(token) DO UPDATE SET user_id=excluded.user_id,binding=excluded.binding,updated_at=now()
            """).params(d.token(),user,d.binding()).update();
    }

    int mark(UUID user, UUID id, boolean seen) {
        return db.sql("""
            UPDATE notification n SET read_at=CASE WHEN ? THEN coalesce(read_at,now()) END
            FROM group_member m WHERE n.id=? AND n.user_id=? AND m.group_id=n.group_id
            AND m.user_id=n.user_id AND m.left_at IS NULL
            """).params(seen,id,user).update();
    }

    int remind(UUID group, UUID actor, UUID payer, long amount) {
        return db.sql("""
            INSERT INTO notification(id,user_id,group_id,event_type,actor_id,amount_paise,event_key,queued)
            SELECT gen_random_uuid(),?,?,'Payment reminder',?,?,'reminder:'||gen_random_uuid(),push_enabled
            FROM app_user WHERE id=? AND NOT EXISTS (SELECT 1 FROM notification WHERE group_id=? AND actor_id=? AND user_id=?
                AND event_type='Payment reminder' AND created_at>now()-interval '24 hours')
            """).params(payer,group,actor,amount,payer,group,actor,payer).update();
    }

    record Target(String token, UUID binding, UUID event) {}
    List<Target> claim() {
        return db.sql("""
            WITH claimed AS (
                UPDATE notification SET queued=false WHERE id IN
                (SELECT id FROM notification WHERE queued ORDER BY created_at LIMIT 25 FOR UPDATE SKIP LOCKED)
                RETURNING *
            )
            SELECT d.token,d.binding,c.id AS event FROM claimed c JOIN device_token d ON d.user_id=c.user_id
            JOIN app_user u ON u.id=c.user_id JOIN group_member m ON m.group_id=c.group_id AND m.user_id=c.user_id
            WHERE m.left_at IS NULL AND c.read_at IS NULL AND d.binding IS NOT NULL AND u.push_enabled
              AND u.session_id IS NOT NULL AND u.refresh_until>now()
            """).query(Target.class).list();
    }

    void revoke(Target t) {
        db.sql("DELETE FROM device_token WHERE token=? AND binding=?").params(t.token(),t.binding()).update();
    }
}
