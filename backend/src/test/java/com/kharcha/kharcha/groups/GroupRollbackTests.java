package com.kharcha.kharcha.groups;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.support.TransactionTemplate;

@SpringBootTest
@ActiveProfiles("test")
class GroupRollbackTests {
    @Autowired GroupService service;
    @Autowired JdbcTemplate db;
    @Autowired TransactionTemplate tx;

    @Test void failedInvitationWriteRollsBackMembershipAndGroup() {
        UUID actor = UUID.randomUUID(), sid = UUID.randomUUID();
        db.update("""
            INSERT INTO app_user(id,full_name,email,password_hash,session_id,refresh_hash,refresh_until)
            VALUES (?,'Test',?,'disabled',?,?,now()+interval '1 day')
            """, actor,actor+"@example.org",sid,UUID.randomUUID().toString());
        var jwt = Jwt.withTokenValue("test").header("alg","HS256")
            .subject(actor.toString()).claim("sid",sid.toString()).build();
        assertThrows(DataIntegrityViolationException.class, () -> tx.executeWithoutResult(status -> {
            var group = service.create(jwt,"Rollback");
            db.update("""
                INSERT INTO group_invitation(id,group_id,issuer_id,code_hash)
                SELECT ?,group_id,issuer_id,code_hash FROM group_invitation WHERE group_id=?
                """,UUID.randomUUID(),group.groupId());
        }));
        assertEquals(0,db.queryForObject("SELECT count(*) FROM ledger_group WHERE creator_id=?",Integer.class,actor));
        assertEquals(0,db.queryForObject("SELECT count(*) FROM group_member WHERE user_id=?",Integer.class,actor));
    }
}
