package com.kharcha.kharcha.dashboard;

import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import com.kharcha.kharcha.auth.AuthService;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;

@Service
@Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
class DashboardService {
    private final AuthService auth;
    private final DashboardRepository repository;

    DashboardService(AuthService auth, DashboardRepository repository) {
        this.auth = auth;
        this.repository = repository;
    }

    Breakdown details(Jwt jwt, UUID group, UUID person) {
        var actor = auth.me(jwt).id();
        if (actor.equals(person) || repository.memberName(group, actor) == null)
            throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        var name = repository.memberName(group, person);
        if (name == null) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        var entries = repository.entries(actor, group, person);
        var total = entries.stream().map(e -> java.math.BigInteger.valueOf(e.delta()))
            .reduce(java.math.BigInteger.ZERO, java.math.BigInteger::add);
        return new Breakdown(group, person, name, total.longValueExact(), entries);
    }

    Dashboard load(Jwt jwt, UUID group) {
        var actor = auth.me(jwt).id();
        var groups = repository.groups(actor).stream()
            .filter(g -> group == null || group.equals(g.groupId())).toList();
        if (group != null && groups.isEmpty()) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        var debts = repository.debts(actor).stream()
            .filter(d -> group == null || group.equals(d.groupId())).toList();
        var pending = repository.pending(actor).stream()
            .filter(p -> group == null || group.equals(p.groupId())).toList();
        long owe = 0, owed = 0;
        for (var debt : debts) {
            if (debt.amountPaise() > 0) owed = Math.addExact(owed, debt.amountPaise());
            else owe = Math.subtractExact(owe, debt.amountPaise());
        }
        return new Dashboard(owe, owed, owed - owe, groups, debts, pending);
    }
}
