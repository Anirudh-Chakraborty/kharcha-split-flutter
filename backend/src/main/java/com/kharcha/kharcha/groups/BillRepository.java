package com.kharcha.kharcha.groups;

import java.util.*;
import java.math.BigDecimal;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@Repository
class BillRepository {
    private final JdbcClient db;
    private final JsonMapper mapper;

    BillRepository(JdbcClient db, JsonMapper mapper) {
        this.db = db;
        this.mapper = mapper;
    }

    Optional<Boolean> replay(UUID group, UUID actor, BillInput input) {
        return db.sql("""
            SELECT coalesce(group_id = ? AND creator_id = ? AND sync_request = cast(? as jsonb), false)
            FROM shared_bill WHERE id = ?
            """).params(group, actor, mapper.writeValueAsString(input), input.id())
            .query(Boolean.class).optional();
    }

    void remember(BillInput input) {
        if (db.sql("UPDATE shared_bill SET sync_request = cast(? as jsonb) WHERE id = ?")
                .params(mapper.writeValueAsString(input), input.id()).update() != 1)
            throw new IllegalStateException("Missing bill");
    }

    private static final String DETAIL = """
        SELECT jsonb_build_object('id',b.id,'creatorId',b.creator_id,'payerId',b.payer_id,
          'payerName',u.full_name,'version',b.version,'amountPaise',b.amount_paise,
          'date',b.bill_date,'description',b.description,'merchant',b.merchant,
          'paymentMode',b.payment_mode,'note',b.note,'method',b.split_method,'deletedAt',b.deleted_at,
          'participants',(SELECT jsonb_agg(jsonb_build_object('id',s.user_id,'name',m.full_name,
             'amountPaise',s.amount_paise,'points',coalesce((percentage*100)::int,1)) ORDER BY s.user_id)
             FROM bill_share s JOIN app_user m ON m.id=s.user_id WHERE s.bill_id=b.id)) AS snapshot
        FROM shared_bill b JOIN app_user u ON u.id=b.payer_id WHERE b.group_id=?
        """;

    List<JsonNode> read(UUID group, UUID id) {
        return db.sql(DETAIL + " AND b.deleted_at IS NULL AND b.id=coalesce(?::uuid,b.id) ORDER BY b.bill_date DESC,b.id")
            .params(group,id).query((rs,n) -> mapper.readTree(rs.getString(1))).list();
    }

    void snapshot(UUID group, UUID id, UUID actor) {
        db.sql("INSERT INTO bill_revision(bill_id,version,actor_id,snapshot) SELECT ?, (snapshot->>'version')::bigint, ?, snapshot FROM ("
            + DETAIL + " AND b.id=?) history").params(id,actor,group,id).update();
    }

    void save(UUID group, UUID actor, BillInput b, long amount, Map<UUID,Long> shares, boolean create) {
        if (create) {
            int added = db.sql("""
                INSERT INTO shared_bill(id,group_id,creator_id,payer_id,amount_paise,description,bill_date,merchant,payment_mode,note,split_method)
                VALUES(?,?,?,?,?,?,?,?,?,?,?) ON CONFLICT DO NOTHING
                """).params(b.id(),group,actor,b.payerId(),amount,b.description().strip(),b.date(),
                    b.merchant(),b.paymentMode(),b.note(),b.method()).update();
            if (added == 0) throw new GroupService.Denied(409,"DUPLICATE_BILL");
        } else {
            db.sql("""
                UPDATE shared_bill SET payer_id=?,amount_paise=?,description=?,bill_date=?,merchant=?,
                payment_mode=?,note=?,split_method=?,version=version+1 WHERE group_id=? AND id=?
                """).params(b.payerId(),amount,b.description().strip(),b.date(),b.merchant(),
                    b.paymentMode(),b.note(),b.method(),group,b.id()).update();
            db.sql("DELETE FROM bill_share WHERE bill_id=?").param(b.id()).update();
        }
        for (var p : b.participants()) {
            db.sql("INSERT INTO bill_share(group_id,bill_id,user_id,amount_paise,percentage) VALUES(?,?,?,?,?::numeric/100)")
                .params(group,b.id(),p.id(),shares.get(p.id()),b.method().equals("EQUAL") ? null : p.points().asInt()).update();
        }
    }

    void delete(UUID group, UUID id) {
        db.sql("UPDATE shared_bill SET deleted_at=now(),version=version+1 WHERE group_id=? AND id=?")
            .params(group,id).update();
    }

    // Signed exposure in each repayment direction, including reservations.
    Map<String,BigDecimal> coverage(UUID group) {
        return db.sql("""
            WITH flows AS (
              SELECT s.user_id debtor,b.payer_id creditor,s.amount_paise amount
              FROM shared_bill b JOIN bill_share s ON s.bill_id=b.id
              WHERE b.group_id=? AND b.deleted_at IS NULL
              UNION ALL SELECT payer_id,receiver_id,-amount_paise FROM settlement_request
              WHERE group_id=? AND status='CONFIRMED'
            ), reserved AS (
              SELECT payer_id a,receiver_id b,sum(amount_paise) held
              FROM settlement_request WHERE group_id=? AND status='PENDING' GROUP BY 1,2
            )
            SELECT concat(a,':',b),coalesce(sum(CASE WHEN debtor=a THEN amount ELSE -amount END),0)-held
            FROM reserved LEFT JOIN flows ON (debtor=a AND creditor=b) OR (debtor=b AND creditor=a)
            GROUP BY a,b,held
            """).params(group,group,group).query(rs -> {
                var result = new HashMap<String,BigDecimal>();
                while (rs.next()) result.put(rs.getString(1),rs.getBigDecimal(2));
                return result;
            });
    }
}
