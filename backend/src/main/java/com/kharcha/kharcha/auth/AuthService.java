package com.kharcha.kharcha.auth;

import java.time.Instant;
import java.util.*;
import java.security.*;
import java.nio.charset.StandardCharsets;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;

@Service
@Transactional
public class AuthService {
    public record Profile(UUID id, String fullName, String email) {
        Profile(AppUser user) { this(user.id, user.fullName, user.email); }
    }
    record Session(Profile user, String accessToken, String refreshToken) {}
    static class Invalid extends RuntimeException {}
    static class Duplicate extends RuntimeException {}
    static class BadReset extends RuntimeException {}

    private final Users users;
    private final PasswordEncoder passwords;
    private final JwtEncoder encoder;
    private final String dummy;
    private static final SecureRandom RANDOM = new SecureRandom();

    AuthService(Users users, PasswordEncoder passwords, JwtEncoder encoder) {
        this.users = users;
        this.passwords = passwords;
        this.encoder = encoder;
        dummy = passwords.encode(token());
    }

    static String token() {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    public static String digest(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    void register(String email, String name, String password) {
        users.insert(UUID.randomUUID(), email, name.strip(), passwords.encode(password));
    }

    Session login(String email, String password) {
        var user = users.findByEmail(email);
        if (!passwords.matches(password, user.map(u -> u.passwordHash).orElse(dummy)))
            throw new Invalid();
        var account = user.filter(u -> u.emailVerified).orElseThrow(Invalid::new);
        if (!account.passwordHash.startsWith("{")) account.passwordHash = passwords.encode(password);
        return issue(account);
    }

    Session google(GoogleIdentity identity, String linkPassword) {
        var existing = users.findByGoogleSubject(identity.subject());
        if (existing.isPresent()) {
            if (linkPassword != null) throw new Invalid();
            return issue(existing.get());
        }
        if (linkPassword == null) {
            users.insertGoogle(UUID.randomUUID(), identity.email(), identity.name(), identity.subject());
            return issue(users.findByGoogleSubject(identity.subject()).orElseThrow(Duplicate::new));
        }
        var user = users.findByEmail(identity.email()).filter(u -> u.emailVerified &&
            u.googleSubject == null && u.passwordHash != null &&
            passwords.matches(linkPassword, u.passwordHash)).orElseThrow(Invalid::new);
        user.googleSubject = identity.subject();
        return issue(user);
    }

    Optional<String> verification(String email) {
        return users.findByEmail(email).filter(u -> !u.emailVerified).map(user -> {
            String code = token();
            user.verificationHash = digest(code);
            user.verificationUntil = Instant.now().plusSeconds(900);
            return code;
        });
    }

    void verify(String code, String password) {
        var user = users.findByVerificationHash(digest(code))
            .filter(u -> u.verificationUntil.isAfter(Instant.now()) &&
                passwords.matches(password, u.passwordHash)).orElseThrow(BadReset::new);
        markVerified(user);
    }

    private void markVerified(AppUser user) {
        user.emailVerified = true;
        user.verificationHash = null;
        user.verificationUntil = null;
    }

    private Session issue(AppUser user) {
        var now = Instant.now();
        user.sessionId = UUID.randomUUID();
        var refresh = token();
        user.refreshHash = digest(refresh);
        user.refreshUntil = now.plusSeconds(2592000);
        var claims = JwtClaimsSet.builder().subject(user.id.toString())
            .claim("sid", user.sessionId.toString()).issuedAt(now).expiresAt(now.plusSeconds(900)).build();
        var header = JwsHeader.with(MacAlgorithm.HS256).build();
        return new Session(new Profile(user),
            encoder.encode(JwtEncoderParameters.from(header, claims)).getTokenValue(), refresh);
    }

    public Profile me(Jwt jwt) {
        return users.findByIdAndSessionId(UUID.fromString(jwt.getSubject()),
            UUID.fromString(jwt.getClaimAsString("sid"))).map(Profile::new).orElseThrow(Invalid::new);
    }

    Session refresh(String token) {
        return issue(users.findByRefreshHash(digest(token))
            .filter(u -> u.refreshUntil.isAfter(Instant.now())).orElseThrow(Invalid::new));
    }

    void logout(String token) {
        users.findByRefreshHash(digest(token)).ifPresent(AppUser::revoke);
    }

    Optional<String> recovery(String email) {
        return users.findByEmail(email).filter(u -> u.passwordHash != null).map(user -> {
            String code = token();
            user.resetHash = digest(code);
            user.resetUntil = Instant.now().plusSeconds(900);
            return code;
        });
    }

    void reset(String token, String password) {
        var user = users.findByResetHash(digest(token))
            .filter(u -> u.resetUntil.isAfter(Instant.now())).orElseThrow(BadReset::new);
        markVerified(user);
        user.passwordHash = passwords.encode(password);
        user.resetHash = null;
        user.resetUntil = null;
        user.revoke();
    }
}
