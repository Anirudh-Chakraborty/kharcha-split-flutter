package com.kharcha.kharcha.dashboard;

import java.util.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
class DashboardController {
    private final DashboardService service;

    DashboardController(DashboardService service) {
        this.service = service;
    }

    @GetMapping("/api/dashboard")
    Dashboard home(@AuthenticationPrincipal Jwt jwt) {
        return service.load(jwt);
    }
}

record Dashboard(long owePaise, long owedPaise, long netPaise,
                 List<Group> groups, List<Debt> debts, List<Pending> pending) {}
record Group(UUID groupId, String groupName) {}
record Debt(UUID groupId, UUID personId, String personName, long amountPaise) {}
record Pending(UUID id, UUID groupId, UUID personId, String personName, long amountPaise, boolean incoming) {}
