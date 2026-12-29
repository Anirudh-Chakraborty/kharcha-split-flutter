package com.kharcha.kharcha.groups;

import tools.jackson.databind.JsonNode;
import java.util.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

record Declaration(@NotNull UUID id, @NotNull UUID receiverId, @NotNull JsonNode amountPaise) {}
record Decision(@NotNull @Pattern(regexp="CONFIRMED|CANCELLED|REJECTED") String status, @Size(max=500) String reason) {}
record Address(@NotBlank @Size(max=100) @Pattern(regexp="[A-Za-z0-9][A-Za-z0-9._-]*@[A-Za-z0-9]+") String upiId) {}

@RestController
@RequestMapping("/api/groups")
class SettlementController {
    private final SettlementService service;
    SettlementController(SettlementService service) { this.service = service; }

    @GetMapping("/receiving-upi")
    Object own(@AuthenticationPrincipal Jwt jwt) {
        return Map.of("upiId",service.upi(jwt,null,null,null));
    }
    @PostMapping("/receiving-upi")
    Object save(@AuthenticationPrincipal Jwt jwt,@Valid @RequestBody Address address) {
        return Map.of("upiId",service.upi(jwt,null,null,address.upiId()));
    }
    @GetMapping("/{group}/receiving-upi/{peer}")
    Object peer(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID group,@PathVariable UUID peer) {
        return Map.of("upiId",service.upi(jwt,group,peer,null));
    }
    @GetMapping("/settlements")
    Object history(@AuthenticationPrincipal Jwt jwt) {
        return Map.of("payments",service.history(jwt));
    }
    @PostMapping("/{group}/settlements")
    Object declare(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID group,@Valid @RequestBody Declaration d) {
        return Map.of("status",service.declare(jwt,group,d));
    }
    @PostMapping("/{group}/settlements/{id}")
    Object decide(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID group,@PathVariable UUID id,
                  @Valid @RequestBody Decision d) {
        return Map.of("status",service.decide(jwt,group,id,d));
    }
    @ExceptionHandler(GroupService.Denied.class)
    ResponseEntity<?> denied(GroupService.Denied e) {
        return ResponseEntity.status(e.status).body(Map.of("code",e.getMessage(),"fields",Map.of()));
    }
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    ResponseEntity<?> invalid() {
        return ResponseEntity.badRequest().body(Map.of("code","INVALID_INPUT","fields",Map.of()));
    }
}
