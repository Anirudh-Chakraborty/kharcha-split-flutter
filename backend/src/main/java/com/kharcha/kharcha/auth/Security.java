package com.kharcha.kharcha.auth;

import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;
import java.time.Duration;
import java.util.Base64;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.*;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.crypto.password.*;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.scheduling.annotation.EnableAsync;

@Configuration
@EnableAsync
class Security {
    @Bean SecretKey signingKey(@Value("${JWT_SECRET}") String secret) {
        byte[] key = Base64.getDecoder().decode(secret);
        if (key.length < 32) throw new IllegalArgumentException("JWT key too short");
        return new SecretKeySpec(key, "HmacSHA256");
    }

    @Bean JwtEncoder encoder(SecretKey key) {
        return NimbusJwtEncoder.withSecretKey(key).build();
    }

    @Bean JwtDecoder decoder(SecretKey key) {
        var decoder = NimbusJwtDecoder.withSecretKey(key).build();
        decoder.setJwtValidator(new JwtTimestampValidator(Duration.ZERO));
        return decoder;
    }

    @Bean PasswordEncoder passwords() {
        var legacy = Pbkdf2PasswordEncoder.defaultsForSpringSecurity_v5_8();
        var bcrypt = new org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder(12);
        // Fixed length input preserves passwords longer than 72 bytes.
        return new PasswordEncoder() {
            public String encode(CharSequence raw) {
                return "{bcrypt-sha256}" + bcrypt.encode(AuthService.digest(raw.toString()));
            }
            public boolean matches(CharSequence raw, String hash) {
                return hash.startsWith("{bcrypt-sha256}")
                    ? bcrypt.matches(AuthService.digest(raw.toString()), hash.substring(15))
                    : legacy.matches(raw, hash);
            }
        };
    }

    @Bean SecurityFilterChain chain(HttpSecurity http) throws Exception {
        return http.csrf(c -> c.disable())
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(a -> a.requestMatchers("/api/auth/me", "/api/inbox", "/api/inbox/**", "/api/dashboard", "/api/balances", "/api/groups", "/api/groups/**").authenticated()
                .requestMatchers(org.springframework.http.HttpMethod.GET, "/health").permitAll()
                .requestMatchers("/api/auth/register", "/api/auth/login", "/api/auth/refresh",
                    "/api/auth/google", "/api/auth/google/link", "/api/auth/verify-email",
                    "/api/auth/resend-verification", "/api/auth/logout", "/api/auth/forgot-password", "/api/auth/reset-password")
                .permitAll().anyRequest().denyAll())
            .oauth2ResourceServer(o -> o.jwt(j -> {}).authenticationEntryPoint((req,res,e) -> {
                res.setStatus(401);
                res.setContentType("application/json");
                res.getWriter().write("{\"code\":\"UNAUTHORIZED\",\"fields\":{}}");
            })).build();
    }
}
