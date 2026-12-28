package com.kharcha.kharcha.groups;

import java.util.*;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

record Summary(UUID groupId, String groupName) {}
record Member(UUID id, String fullName, boolean admin, boolean self) {}
record Preview(String groupName, String creatorName, int memberCount) {}

@Repository
class GroupRepository {
    private final JdbcClient db;

    GroupRepository(JdbcClient db) { this.db = db; }

    List<Summary> list(UUID actor) {
        return db.sql("""
            SELECT g.id group_id, g.name group_name FROM ledger_group g
            JOIN group_member m ON m.group_id=g.id
            WHERE m.user_id=? AND m.left_at IS NULL ORDER BY g.name,g.id
            """).param(actor).query(Summary.class).list();
    }

    void create(UUID id, String name, UUID actor) {
        db.sql("INSERT INTO ledger_group(id,name,creator_id) VALUES (?,?,?)")
            .params(id,name,actor).update();
    }

    Optional<UUID> lock(UUID id) {
        return db.sql("SELECT creator_id FROM ledger_group WHERE id=? FOR UPDATE")
            .param(id).query(UUID.class).optional();
    }

    Optional<String> nameForMember(UUID id, UUID actor) {
        return db.sql("""
            SELECT g.name FROM ledger_group g JOIN group_member m ON g.id=m.group_id
            WHERE g.id=? AND m.user_id=? AND m.left_at IS NULL
            """).params(id,actor).query(String.class).optional();
    }

    List<Member> members(UUID id, UUID actor) {
        return db.sql("""
            SELECT u.id,u.full_name,u.id=g.creator_id AS admin,u.id=? AS self
            FROM group_member m JOIN app_user u ON u.id=m.user_id
            JOIN ledger_group g ON g.id=m.group_id
            WHERE g.id=? AND m.left_at IS NULL ORDER BY u.full_name,u.id
            """).params(actor,id).query(Member.class).list();
    }

    boolean add(UUID id, UUID actor) {
        return db.sql("""
            INSERT INTO group_member(group_id,user_id) VALUES (?,?)
            ON CONFLICT(group_id,user_id) DO UPDATE SET left_at=NULL
            WHERE group_member.left_at IS NOT NULL
            """).params(id,actor).update() == 1;
    }

    void leave(UUID id, UUID actor) {
        db.sql("UPDATE group_member SET left_at=clock_timestamp() WHERE group_id=? AND user_id=?")
            .params(id,actor).update();
    }

    Optional<Preview> preview(String hash) {
        return db.sql("""
            SELECT g.name group_name,u.full_name creator_name,
              (SELECT count(*) FROM group_member WHERE group_id=g.id AND left_at IS NULL) member_count
            FROM group_invitation i JOIN ledger_group g ON g.id=i.group_id
            JOIN app_user u ON u.id=g.creator_id WHERE i.code_hash=? AND i.revoked_at IS NULL
            """).param(hash).query(Preview.class).optional();
    }

    Optional<UUID> resolve(String hash) {
        return db.sql("SELECT group_id FROM group_invitation WHERE code_hash=? AND revoked_at IS NULL")
            .param(hash).query(UUID.class).optional();
    }

    Optional<UUID> invitation(UUID id) {
        return db.sql("SELECT id FROM group_invitation WHERE group_id=? AND revoked_at IS NULL")
            .param(id).query(UUID.class).optional();
    }

    void issue(UUID seed, UUID id, UUID actor, String hash) {
        db.sql("INSERT INTO group_invitation(id,group_id,issuer_id,code_hash) VALUES (?,?,?,?)")
            .params(seed,id,actor,hash).update();
    }

    void revoke(UUID id) {
        db.sql("UPDATE group_invitation SET revoked_at=clock_timestamp() WHERE group_id=? AND revoked_at IS NULL")
            .param(id).update();
    }
}
