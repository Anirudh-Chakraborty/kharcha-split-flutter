package com.kharcha.kharcha.auth;

import java.time.*;
import java.util.*;
import org.springframework.beans.factory.annotation.*;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.stereotype.Component;

record GoogleIdentity(String subject, String email, String name) {}

@Component
class GoogleVerifier {
    private final String audience;
    private final JwtDecoder decoder;

    @Autowired
    GoogleVerifier(@Value("${GOOGLE_WEB_CLIENT_ID:}") String audience) {
        this(audience, NimbusJwtDecoder.withJwkSetUri("https://www.googleapis.com/oauth2/v3/certs").build());
    }

    GoogleVerifier(String audience, JwtDecoder decoder) {
        this.audience = audience;
        this.decoder = decoder;
    }

    GoogleIdentity verify(String token) {
        try {
            if (audience.isBlank()) throw new AuthService.Invalid();
            var jwt = decoder.decode(token);
            String subject = jwt.getSubject();
            String email = jwt.getClaimAsString("email").toLowerCase(Locale.ROOT);
            String name = jwt.getClaimAsString("name");
            if (!Set.of("accounts.google.com","https://accounts.google.com").contains(jwt.getClaimAsString("iss"))
                || !jwt.getAudience().contains(audience) || !jwt.getExpiresAt().isAfter(Instant.now())
                || !Boolean.TRUE.equals(jwt.getClaims().get("email_verified"))
                || subject.isBlank() || subject.length() > 255 || email.length() > 254
                || !email.matches("[^@\\s]+@[^@\\s]+")) throw new AuthService.Invalid();
            return new GoogleIdentity(subject, email,
                name == null || name.isBlank() || name.length() > 100 ? "Kharcha user" : name);
        } catch (RuntimeException ignored) {
            throw new AuthService.Invalid();
        }
    }
}
