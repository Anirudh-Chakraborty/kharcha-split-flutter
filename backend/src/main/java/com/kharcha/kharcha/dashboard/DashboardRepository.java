package com.kharcha.kharcha.dashboard;

import java.util.*;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class DashboardRepository {
    private final JdbcClient db;

    DashboardRepository(JdbcClient db) {
        this.db = db;
    }

    public boolean blocksExit(UUID actor, UUID group) {
        return debts(actor).stream().anyMatch(d -> group.equals(d.groupId()))
            || pending(actor).stream().anyMatch(p -> group.equals(p.groupId()));
    }

    List<Group> groups(UUID actor) {
        return db.sql("""
            SELECT m.group_id, g.name AS group_name
            FROM group_member m JOIN ledger_group g ON g.id = m.group_id
            WHERE m.user_id = :actor AND m.left_at IS NULL ORDER BY g.name, g.id
            """).param("actor", actor).query(Group.class).list();
    }

    private static final String PAIRS = """
            WITH entries AS (
                SELECT b.group_id, b.payer_id AS credit, s.user_id AS debit, s.amount_paise,
                       b.id, 'BILL' AS kind, b.description, b.bill_date AS entry_date
                FROM shared_bill b JOIN bill_share s ON s.bill_id = b.id
                WHERE b.deleted_at IS NULL AND b.payer_id <> s.user_id
                    AND :actor IN (b.payer_id, s.user_id)
                UNION ALL
                SELECT group_id, payer_id, receiver_id, amount_paise,
                       id, 'CONFIRMED', 'Confirmed repayment', CAST(resolved_at AT TIME ZONE 'UTC' AS date)
                FROM settlement_request
                WHERE status = 'CONFIRMED' AND :actor IN (payer_id, receiver_id)
            ), pairs AS (
                SELECT id, kind, description, entry_date, group_id, CASE WHEN credit = :actor THEN debit ELSE credit END AS person_id,
                       CASE WHEN credit = :actor THEN amount_paise ELSE -amount_paise END AS delta
                FROM entries WHERE amount_paise > 0
            )
            """;

    String memberName(UUID group, UUID person) {
        return db.sql("""
            SELECT u.full_name FROM group_member m JOIN app_user u ON u.id=m.user_id
            WHERE m.group_id=? AND m.user_id=? AND m.left_at IS NULL
            """).params(group, person).query(String.class).optional().orElse(null);
    }

    List<Entry> entries(UUID actor, UUID group, UUID person) {
        return db.sql(PAIRS + """
            SELECT id, kind, description, entry_date, delta FROM pairs
            WHERE group_id=:groupId AND person_id=:person
            ORDER BY entry_date DESC, kind, id
            """).param("actor", actor).param("groupId", group).param("person", person)
            .query(Entry.class).list();
    }

    List<Debt> debts(UUID actor) {
        return db.sql(PAIRS + """
            SELECT p.group_id, p.person_id, u.full_name AS person_name, CAST(sum(p.delta) AS bigint) AS amount_paise
            FROM pairs p JOIN app_user u ON u.id = p.person_id
            JOIN group_member m ON m.group_id = p.group_id AND m.user_id = :actor AND m.left_at IS NULL
            GROUP BY p.group_id, p.person_id, u.full_name HAVING sum(p.delta) <> 0
            ORDER BY p.group_id, p.person_id
            """).param("actor", actor).query(Debt.class).list();
    }

    List<Pending> pending(UUID actor) {
        return db.sql("""
            SELECT s.id, s.group_id, u.id AS person_id, u.full_name AS person_name,
                   s.amount_paise, s.receiver_id = :actor AS incoming
            FROM settlement_request s
            JOIN group_member m ON m.group_id = s.group_id AND m.user_id = :actor AND m.left_at IS NULL
            JOIN app_user u ON u.id = CASE WHEN s.receiver_id = :actor THEN s.payer_id ELSE s.receiver_id END
            WHERE s.status = 'PENDING' AND :actor IN (s.receiver_id, s.payer_id)
            ORDER BY s.created_at DESC, s.id
            """).param("actor", actor).query(Pending.class).list();
    }
    public long remindable(UUID actor, UUID group, UUID payer) {
        long due = debts(actor).stream().filter(d -> group.equals(d.groupId()) && payer.equals(d.personId()))
            .mapToLong(Debt::amountPaise).findFirst().orElse(0);
        if (due <= 0) return 0;
        for (var p : pending(actor))
            if (p.incoming() && group.equals(p.groupId()) && payer.equals(p.personId()))
                due = Math.subtractExact(due,p.amountPaise());
        return due;
    }
}
