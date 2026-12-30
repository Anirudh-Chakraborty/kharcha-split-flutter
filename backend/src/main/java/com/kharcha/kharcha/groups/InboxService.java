package com.kharcha.kharcha.groups;

import com.kharcha.kharcha.auth.AuthService;
import com.kharcha.kharcha.dashboard.DashboardRepository;
import java.util.*;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional
class InboxService {
    private final AuthService auth;
    private final InboxRepository store;
    private final GroupRepository groups;
    private final DashboardRepository dashboard;

    InboxService(AuthService auth, InboxRepository store, GroupRepository groups, DashboardRepository dashboard) {
        this.auth = auth;
        this.store = store;
        this.groups = groups;
        this.dashboard = dashboard;
    }

    Object list(Jwt jwt) {
        UUID user = auth.me(jwt).id();
        return Map.of("events", store.events(user), "pushEnabled", store.enabled(user));
    }

    void read(Jwt jwt, UUID id, boolean seen) {
        if (store.mark(auth.me(jwt).id(), id, seen) != 1)
            throw new GroupService.Denied(403, "FORBIDDEN");
    }

    void profile(Jwt jwt, Preferences body) { store.save(auth.me(jwt).id(), body); }

    void register(Jwt jwt, Device device) {
        UUID user = auth.me(jwt).id();
        if (!store.enabled(user)) throw new GroupService.Denied(403,"FORBIDDEN");
        store.register(user,device);
    }

    void remind(Jwt jwt, UUID group, UUID payer) {
        groups.lock(group).orElseThrow(() -> new GroupService.Denied(403,"FORBIDDEN"));
        UUID actor = auth.me(jwt).id();
        if (actor.equals(payer) || groups.nameForMember(group,actor).isEmpty()
            || groups.nameForMember(group,payer).isEmpty())
            throw new GroupService.Denied(403,"FORBIDDEN");
        long available = dashboard.remindable(actor,group,payer);
        if (available <= 0) throw new GroupService.Denied(409,"NOT_OUTSTANDING");
        if (store.remind(group,actor,payer,available) != 1)
            throw new GroupService.Denied(429,"REMINDER_LIMIT");
    }
}
