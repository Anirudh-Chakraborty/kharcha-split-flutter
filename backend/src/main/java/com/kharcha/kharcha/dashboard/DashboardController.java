package com.kharcha.kharcha.dashboard;

import java.util.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
class DashboardController {
    private final DashboardService service;

    @ExceptionHandler(org.springframework.web.server.ResponseStatusException.class)
    org.springframework.http.ResponseEntity<?> denied(org.springframework.web.server.ResponseStatusException e) {
        return org.springframework.http.ResponseEntity.status(e.getStatusCode())
            .body(Map.of("code", "FORBIDDEN", "fields", Map.of()));
    }

    @ExceptionHandler(org.springframework.web.method.annotation.MethodArgumentTypeMismatchException.class)
    org.springframework.http.ResponseEntity<?> malformed() {
        return org.springframework.http.ResponseEntity.badRequest()
            .body(Map.of("code", "INVALID_ID", "fields", Map.of()));
    }

    DashboardController(DashboardService service) {
        this.service = service;
    }

    @GetMapping({"/api/dashboard", "/api/balances"})
    Dashboard home(@AuthenticationPrincipal Jwt jwt) {
        return service.load(jwt, null);
    }

    @GetMapping("/api/groups/{groupId}/balances")
    Dashboard group(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID groupId) {
        return service.load(jwt, groupId);
    }

    @GetMapping("/api/groups/{groupId}/balances/{personId}")
    Breakdown details(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID groupId,
                      @PathVariable UUID personId) {
        return service.details(jwt, groupId, personId);
    }
}

record Dashboard(long owePaise, long owedPaise, long netPaise,
                 List<Group> groups, List<Debt> debts, List<Pending> pending) {}
record Group(UUID groupId, String groupName) {}
record Debt(UUID groupId, UUID personId, String personName, long amountPaise) {}
record Pending(UUID id, UUID groupId, UUID personId, String personName, long amountPaise, boolean incoming) {}

record Entry(UUID id, String kind, String description, java.time.LocalDate entryDate, long delta) {}
record Breakdown(UUID groupId, UUID personId, String personName, long amountPaise, List<Entry> entries) {}
