package com.kharcha.kharcha.groups;

import java.util.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.ResponseEntity;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

record Seen(@NotNull Boolean seen) {}
record Preferences(@NotBlank @Size(max=100) String fullName, @NotNull Boolean pushEnabled) {}
record Device(@NotBlank @Size(max=4096) String token, @NotNull UUID binding) {}

@RestController
@RequestMapping("/api/inbox")
class InboxController {
    private final InboxService inbox;
    InboxController(InboxService inbox) { this.inbox = inbox; }

    @GetMapping
    Object list(@AuthenticationPrincipal Jwt jwt) { return inbox.list(jwt); }

    @PostMapping("/{id}/read")
    Object read(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Seen body) {
        inbox.read(jwt,id,body.seen());
        return Map.of();
    }

    @PostMapping("/profile")
    Object profile(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Preferences body) {
        inbox.profile(jwt,body);
        return Map.of();
    }

    @PostMapping("/device")
    Object register(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Device body) {
        inbox.register(jwt,body);
        return Map.of();
    }

    @PostMapping("/{group}/remind/{payer}")
    Object remind(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID group, @PathVariable UUID payer) {
        inbox.remind(jwt,group,payer);
        return Map.of();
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
