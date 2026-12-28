package com.kharcha.kharcha.groups;

import java.util.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.http.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

@RestController
@RequestMapping("/api/groups")
class GroupController {
    record Create(@NotBlank @Size(max=100) @Pattern(regexp="[^\\p{Cntrl}]+") String name) {}
    record Invite(@NotNull @Pattern(regexp="[A-F0-9]{20}") String code) {}

    private final GroupService service;
    GroupController(GroupService service) { this.service = service; }

    @GetMapping
    Map<String,List<Summary>> list(@AuthenticationPrincipal Jwt jwt) {
        return Map.of("groups", service.list(jwt));
    }

    @PostMapping
    Details create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Create body) {
        return service.create(jwt, body.name());
    }

    @GetMapping("/{id}")
    Details details(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.details(jwt, id);
    }

    @PostMapping("/preview")
    Preview preview(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Invite body) {
        return service.preview(jwt, body.code());
    }

    @PostMapping("/join")
    Details join(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Invite body) {
        return service.join(jwt, body.code());
    }

    @PostMapping("/{id}/regenerate")
    Details regenerate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.changeInvite(jwt, id, true);
    }

    @PostMapping("/{id}/revoke")
    Details revoke(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.changeInvite(jwt, id, false);
    }

    @PostMapping("/{id}/leave")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void leave(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { service.leave(jwt, id); }

    @ExceptionHandler(GroupService.Denied.class)
    ResponseEntity<?> denied(GroupService.Denied error) {
        return ResponseEntity.status(error.status).body(Map.of("code", error.getMessage(), "fields", Map.of()));
    }

    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    ResponseEntity<?> malformed() {
        return ResponseEntity.badRequest().body(Map.of("code","INVALID_INPUT","fields",Map.of("id","Invalid group ID")));
    }
}
