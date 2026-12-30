package com.kharcha.kharcha.groups;

import java.time.LocalDate;
import java.util.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import tools.jackson.databind.JsonNode;

record Part(@NotNull UUID id, @NotNull JsonNode points) {}
record BillInput(@NotNull UUID id, @NotNull JsonNode version, @NotNull JsonNode amountPaise,
    @NotBlank @Size(max=255) String description, @NotNull LocalDate date, @NotNull UUID payerId,
    @Size(max=150) String merchant, @Size(max=50) String paymentMode, @Size(max=4000) String note,
    @NotNull @Pattern(regexp="EQUAL|PERCENTAGE") String method,
    @NotEmpty List<@NotNull @Valid Part> participants) {}

@RestController
@RequestMapping("/api/groups/{group}/bills")
class BillController {
    record Delete(@NotNull JsonNode version) {}
    private final BillService service;
    BillController(BillService service) { this.service = service; }

    @GetMapping
    Object list(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID group) {
        return Map.of("bills", service.read(jwt, group, null));
    }
    @GetMapping("/{id}")
    Object one(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID group, @PathVariable UUID id) {
        return service.read(jwt, group, id).get(0);
    }
    @PostMapping("/sync")
    Object sync(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID group,
                @Valid @RequestBody BillInput input) {
        return service.sync(jwt, group, input);
    }

    @PostMapping
    Object create(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID group, @Valid @RequestBody BillInput input) {
        return service.write(jwt, group, null, input, input.version());
    }
    @PostMapping("/{id}/edit")
    Object edit(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID group, @PathVariable UUID id,
                @Valid @RequestBody BillInput input) {
        return service.write(jwt, group, id, input, input.version());
    }
    @PostMapping("/{id}/delete")
    Object delete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID group, @PathVariable UUID id,
                  @Valid @RequestBody Delete input) {
        return service.write(jwt, group, id, null, input.version());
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
