package com.kharcha.kharcha.groups;

import com.kharcha.kharcha.auth.AuthService;
import java.util.*;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import tools.jackson.databind.JsonNode;

@Service
@Transactional
class SettlementService {
    private final AuthService auth;
    private final GroupRepository groups;
    private final BillRepository bills;

    SettlementService(AuthService auth, GroupRepository groups, BillRepository bills, SettlementRepository store) {
        this.auth = auth;
        this.groups = groups;
        this.bills = bills;
        this.store = store;
    }
    private final SettlementRepository store;

    private UUID member(Jwt jwt, UUID group, UUID peer) {
        UUID actor = auth.me(jwt).id();
        if (groups.nameForMember(group,actor).isEmpty() || (peer!=null &&
            (actor.equals(peer) || groups.nameForMember(group,peer).isEmpty())))
            throw new GroupService.Denied(403,"FORBIDDEN");
        return actor;
    }

    String upi(Jwt jwt, UUID group, UUID peer, String value) {
        UUID actor = group==null ? auth.me(jwt).id() : member(jwt,group,peer);
        return store.upi(peer==null ? actor : peer,value);
    }

    Object history(Jwt jwt) { return store.history(auth.me(jwt).id()); }

    private GroupService.Denied conflict() { return new GroupService.Denied(409,"PAYMENT_CONFLICT"); }

    String declare(Jwt jwt, UUID group, Declaration d) {
        groups.lock(group).orElseThrow(this::conflict);
        UUID actor = member(jwt,group,d.receiverId());
        var n = d.amountPaise();
        if (!n.isIntegralNumber() || !n.canConvertToLong() || n.asLong()<=0)
            throw new GroupService.Denied(400,"INVALID_AMOUNT");
        if (!store.insert(group,actor,d,n.asLong())) {
            var old = store.find(group,d.id());
            if (old==null || !actor.equals(old.payerId()) || !d.receiverId().equals(old.receiverId())
                || n.asLong()!=old.amountPaise()) throw conflict();
            return old.status();
        }
        // Includes the tentative insert. Failure rolls it back under the same group lock.
        if (bills.coverage(group).get(actor+":"+d.receiverId()).signum()<0)
            throw new GroupService.Denied(409,"EXCEEDS_AVAILABLE");
        return "PENDING";
    }

    String decide(Jwt jwt, UUID group, UUID id, Decision d) {
        groups.lock(group).orElseThrow(this::conflict);
        UUID actor = member(jwt,group,null);
        var p = store.find(group,id);
        if (p==null || !actor.equals("CANCELLED".equals(d.status()) ? p.payerId() : p.receiverId()))
            throw new GroupService.Denied(403,"FORBIDDEN");
        if ("REJECTED".equals(d.status()) ? d.reason()==null || d.reason().isBlank() : d.reason()!=null)
            throw new GroupService.Denied(400,"INVALID_REASON");
        if (p.status().equals(d.status()) && Objects.equals(p.reason(),d.reason())) return p.status();
        if (!"PENDING".equals(p.status())) throw conflict();
        if ("CONFIRMED".equals(d.status()) &&
            bills.coverage(group).get(p.payerId()+":"+p.receiverId()).signum()<0) throw conflict();
        if (store.resolve(group,id,d)!=1) throw conflict();
        return d.status();
    }
}
