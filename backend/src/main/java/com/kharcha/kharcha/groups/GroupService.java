package com.kharcha.kharcha.groups;

import com.kharcha.kharcha.auth.AuthService;
import com.kharcha.kharcha.dashboard.DashboardRepository;
import java.util.*;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;

record Details(UUID groupId, String groupName, boolean admin, List<Member> members, String code, String link) {}

@Service
@Transactional
class GroupService {
    private final AuthService auth;
    private final GroupRepository groups;
    private final DashboardRepository balances;

    GroupService(AuthService auth, GroupRepository groups, DashboardRepository balances) {
        this.auth = auth;
        this.groups = groups;
        this.balances = balances;
    }

    static class Denied extends RuntimeException {
        final int status;
        Denied(int status, String code) { super(code); this.status = status; }
    }

    private Denied forbidden() { return new Denied(403, "FORBIDDEN"); }
    private Denied invalid() { return new Denied(404, "INVALID_INVITE"); }

    // The random invitation UUID is a private seed. Keep codes stable across JWT key rotation.
    private String code(UUID seed) {
        return AuthService.digest("kharcha-invite:" + seed).substring(0, 20).toUpperCase(Locale.ROOT);
    }

    private void issue(UUID id, UUID actor) {
        var seed = UUID.randomUUID();
        groups.issue(seed, id, actor, AuthService.digest(code(seed)));
    }

    List<Summary> list(Jwt jwt) { return groups.list(auth.me(jwt).id()); }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    Details details(Jwt jwt, UUID id) { return details(auth.me(jwt).id(), id); }

    private Details details(UUID actor, UUID id) {
        var name = groups.nameForMember(id, actor).orElseThrow(this::forbidden);
        var members = groups.members(id, actor);
        boolean admin = members.stream().anyMatch(m -> m.self() && m.admin());
        String code = groups.invitation(id).map(this::code).orElse(null);
        return new Details(id, name, admin, members, code, code == null ? null : "kharcha://join/" + code);
    }

    Details create(Jwt jwt, String name) {
        var actor = auth.me(jwt).id();
        var id = UUID.randomUUID();
        groups.create(id, name.strip(), actor);
        groups.add(id, actor);
        issue(id, actor);
        return details(actor, id);
    }

    Preview preview(Jwt jwt, String code) {
        auth.me(jwt);
        return groups.preview(AuthService.digest(code)).orElseThrow(this::invalid);
    }

    Details join(Jwt jwt, String code) {
        var actor = auth.me(jwt).id();
        var hash = AuthService.digest(code);
        var id = groups.resolve(hash).orElseThrow(this::invalid);
        groups.lock(id).orElseThrow(this::invalid);
        // Rotation may have committed while waiting for the group lock.
        groups.resolve(hash).filter(id::equals).orElseThrow(this::invalid);
        if (!groups.add(id, actor)) throw new Denied(409, "ALREADY_MEMBER");
        return details(actor, id);
    }

    Details changeInvite(Jwt jwt, UUID id, boolean regenerate) {
        var actor = auth.me(jwt).id();
        groups.lock(id).filter(actor::equals).orElseThrow(this::forbidden);
        groups.nameForMember(id, actor).orElseThrow(this::forbidden);
        groups.revoke(id);
        if (regenerate) issue(id, actor);
        return details(actor, id);
    }

    void leave(Jwt jwt, UUID id) {
        var actor = auth.me(jwt).id();
        var creator = groups.lock(id).orElseThrow(this::forbidden);
        groups.nameForMember(id, actor).orElseThrow(this::forbidden);
        if (creator.equals(actor)) throw new Denied(409, "ADMIN_REQUIRED");
        if (balances.blocksExit(actor, id)) throw new Denied(409, "OUTSTANDING");
        groups.leave(id, actor);
    }
}
