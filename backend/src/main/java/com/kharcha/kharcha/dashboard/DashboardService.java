package com.kharcha.kharcha.dashboard;

import com.kharcha.kharcha.auth.AuthService;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;

@Service
class DashboardService {
    private final AuthService auth;
    private final DashboardRepository repository;

    DashboardService(AuthService auth, DashboardRepository repository) {
        this.auth = auth;
        this.repository = repository;
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    Dashboard load(Jwt jwt) {
        var actor = auth.me(jwt).id();
        var debts = repository.debts(actor);
        long owe = 0, owed = 0;
        for (var debt : debts) {
            if (debt.amountPaise() > 0) owed = Math.addExact(owed, debt.amountPaise());
            else owe = Math.subtractExact(owe, debt.amountPaise());
        }
        return new Dashboard(owe, owed, owed - owe, repository.groups(actor), debts, repository.pending(actor));
    }
}
