package com.kharcha.kharcha.groups;

import com.kharcha.kharcha.auth.AuthService;
import java.util.*;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import tools.jackson.databind.JsonNode;

@Service
@Transactional
class BillService {
    private final AuthService auth;
    private final GroupRepository groups;
    private final BillRepository bills;

    BillService(AuthService auth, GroupRepository groups, BillRepository bills) {
        this.auth = auth;
        this.groups = groups;
        this.bills = bills;
    }

    private static GroupService.Denied denied(int status, String code) {
        return new GroupService.Denied(status, code);
    }

    private List<JsonNode> lookup(UUID group, UUID id) {
        var rows = bills.read(group, id);
        if (id != null && rows.isEmpty()) throw denied(404, "BILL_NOT_FOUND");
        return rows;
    }

    @Transactional(readOnly=true, isolation=Isolation.REPEATABLE_READ)
    List<JsonNode> read(Jwt jwt, UUID group, UUID id) {
        if (groups.nameForMember(group, auth.me(jwt).id()).isEmpty()) throw denied(403,"FORBIDDEN");
        return lookup(group, id);
    }

    static long integer(JsonNode value) {
        if (!value.isIntegralNumber() || !value.canConvertToLong()) throw denied(400,"INVALID_INPUT");
        return value.asLong();
    }

    record Fraction(UUID id, long remainder) {}

    static Map<UUID,Long> split(long amount, boolean equal, List<Part> parts) {
        if (amount <= 0 || parts.isEmpty()) throw denied(400,"INVALID_AMOUNT");
        long scale = equal ? parts.size() : 10000;
        long total = 0, left = amount;
        var shares = new HashMap<UUID,Long>();
        var order = new ArrayList<Fraction>();
        for (var p : parts) {
            long w = integer(p.points());
            if (w < 0 || w > scale || (equal && w != 1)) throw denied(400,"INVALID_PERCENTAGE");
            total += w;
            if (total > scale) throw denied(400,"INVALID_PERCENTAGE");
            // Divide first to bound both products even at Long.MAX_VALUE.
            long product = amount % scale * w;
            long share = amount / scale * w + product / scale;
            if (shares.put(p.id(),share) != null) throw denied(400,"DUPLICATE_PARTICIPANT");
            order.add(new Fraction(p.id(),product % scale));
            left -= share;
        }
        if (total != scale) throw denied(400,"INVALID_PERCENTAGE");
        order.sort(Comparator.comparingLong(Fraction::remainder).reversed().thenComparing(x -> x.id().toString()));
        for (int i=0; i<left; i++) shares.merge(order.get(i).id(),1L,Long::sum);
        return shares;
    }

    Map<String,UUID> sync(Jwt jwt, UUID group, BillInput input) {
        UUID actor = auth.me(jwt).id();
        groups.lock(group).orElseThrow(() -> denied(403, "FORBIDDEN"));
        if (groups.nameForMember(group, actor).isEmpty()) throw denied(403, "FORBIDDEN");
        var replay = bills.replay(group, actor, input);
        if (replay.isEmpty()) {
            write(jwt, group, null, input, input.version());
            bills.remember(input);
        } else if (!replay.get()) {
            throw denied(409, "KEY_CONFLICT");
        }
        return Map.of("id", input.id());
    }

    Object write(Jwt jwt, UUID group, UUID path, BillInput input, JsonNode version) {
        UUID actor = auth.me(jwt).id();
        groups.lock(group).orElseThrow(() -> denied(403,"FORBIDDEN"));
        var active = new HashSet<UUID>();
        for (var member : groups.members(group,actor)) active.add(member.id());
        if (!active.contains(actor)) throw denied(403,"FORBIDDEN");
        UUID id = path == null ? input.id() : path;
        if (input != null && !input.id().equals(id)) throw denied(400,"INVALID_ID");
        long expected = integer(version);
        if (path != null) {
            var old = lookup(group,id).get(0);
            if (!old.get("creatorId").asString().equals(actor.toString())) throw denied(403,"FORBIDDEN");
            if (old.get("version").asLong() != expected) throw denied(409,"STALE_VERSION");
            if (!active.contains(UUID.fromString(old.get("payerId").asString()))) throw denied(409,"FORMER_MEMBER");
            for (var p : old.get("participants"))
                if (!active.contains(UUID.fromString(p.get("id").asString()))) throw denied(409,"FORMER_MEMBER");
        } else if (expected != 0) throw denied(400,"INVALID_VERSION");

        var before = bills.coverage(group);
        if (input == null) bills.delete(group,id);
        else {
            long amount = integer(input.amountPaise());
            var shares = split(amount,input.method().equals("EQUAL"),input.participants());
            if (!active.contains(input.payerId()) || !active.containsAll(shares.keySet()))
                throw denied(400,"INVALID_MEMBER");
            bills.save(group,actor,input,amount,shares,path == null);
        }
        if (!before.isEmpty()) bills.coverage(group).forEach((pair,remaining) -> {
            if (remaining.signum() < 0 && remaining.compareTo(before.get(pair)) < 0)
                throw denied(409,"PROTECTED_SETTLEMENT");
        });
        bills.snapshot(group,id,actor);
        return input == null ? Map.of() : lookup(group,id).get(0);
    }
}
