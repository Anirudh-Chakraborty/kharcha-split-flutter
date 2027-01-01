package com.kharcha.kharcha.auth;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.util.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.http.*;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.*;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import static com.kharcha.kharcha.auth.AuthService.*;

@RestController
@RequestMapping("/api/auth")
class AuthController {
    record Registration(@NotBlank @Size(max=100) String fullName,
        @NotBlank @Email @Size(max=254) String email,
        @NotBlank @Size(min=12,max=128) String password) {}
    record Login(@NotBlank @Email @Size(max=254) String email,
        @NotBlank @Size(max=128) String password) {}
    record Refresh(@NotBlank @Size(max=128) String refreshToken) {}
    record Forgot(@NotBlank @Email @Size(max=254) String email) {}
    record Reset(@NotBlank @Size(max=128) String token,
        @NotBlank @Size(min=12,max=128) String password) {}

    private final AuthService auth;
    record Google(@NotBlank @Size(max=8192) String idToken) {}
    record Link(@NotBlank @Size(max=8192) String idToken, @NotBlank @Size(max=128) String password) {}

    private final GoogleVerifier google;
    private final RecoveryMail mail;
    private final Map<String,Integer> attempts = new HashMap<>();
    private long minute;

    AuthController(AuthService auth, RecoveryMail mail, GoogleVerifier google) {
        this.google = google;
        this.auth = auth;
        this.mail = mail;
    }

    static class Limited extends RuntimeException {}

    @ModelAttribute
    synchronized void throttle(HttpServletRequest request) {
        long now = System.currentTimeMillis() / 60000;
        if (minute != now) {
            attempts.clear();
            minute = now;
        }
        String path = request.getServletPath();
        int limit = (path.endsWith("forgot-password") || path.endsWith("resend-verification")) ? 4 : path.endsWith("/me") ? 120 : 15;
        if (attempts.size() >= 50000 ||
            attempts.merge(request.getRemoteAddr() + path, 1, Integer::sum) > limit)
            throw new Limited();
    }

    @PostMapping("/register") @ResponseStatus(HttpStatus.ACCEPTED)
    void register(@Valid @RequestBody Registration body) {
        String email = body.email.toLowerCase(Locale.ROOT);
        auth.register(email, body.fullName, body.password);
        mail.send(email, true);
    }

    @PostMapping("/google")
    Session google(@Valid @RequestBody Google body) {
        return auth.google(google.verify(body.idToken), null);
    }

    @PostMapping("/google/link")
    Session link(@Valid @RequestBody Link body) {
        return auth.google(google.verify(body.idToken), body.password);
    }

    @PostMapping("/verify-email") @ResponseStatus(HttpStatus.NO_CONTENT)
    void verify(@Valid @RequestBody Reset body) {
        auth.verify(body.token, body.password);
    }

    @PostMapping("/resend-verification") @ResponseStatus(HttpStatus.ACCEPTED)
    void resend(@Valid @RequestBody Forgot body) {
        mail.send(body.email.toLowerCase(Locale.ROOT), true);
    }

    @PostMapping("/login")
    Session login(@Valid @RequestBody Login body) {
        return auth.login(body.email.toLowerCase(Locale.ROOT), body.password);
    }

    @GetMapping("/me")
    Profile me(@AuthenticationPrincipal Jwt jwt) { return auth.me(jwt); }

    @PostMapping("/refresh")
    Session refresh(@Valid @RequestBody Refresh body) { return auth.refresh(body.refreshToken); }

    @PostMapping("/logout") @ResponseStatus(HttpStatus.NO_CONTENT)
    void logout(@Valid @RequestBody Refresh body) { auth.logout(body.refreshToken); }

    @PostMapping("/forgot-password") @ResponseStatus(HttpStatus.ACCEPTED)
    void forgot(@Valid @RequestBody Forgot body) { mail.send(body.email.toLowerCase(Locale.ROOT), false); }

    @PostMapping("/reset-password") @ResponseStatus(HttpStatus.NO_CONTENT)
    void reset(@Valid @RequestBody Reset body) { auth.reset(body.token, body.password); }
}

@Service
class RecoveryMail {
    private final ObjectProvider<MailSender> sender;
    private final AuthService auth;
    private final String from;

    RecoveryMail(ObjectProvider<MailSender> sender, AuthService auth, @Value("${MAIL_FROM:}") String from) {
        this.sender = sender;
        this.auth = auth;
        this.from = from;
    }

    @Value("${VERIFY_URL:}") String verifyUrl;
    @Value("${RESET_URL:}") String resetUrl;

    @Async
    public void send(String email, boolean verify) {
        try {
            var delivery = sender.getIfAvailable();
            if (delivery == null || from.isBlank()) return;
            (verify ? auth.verification(email) : auth.recovery(email)).ifPresent(code -> {
                var message = new SimpleMailMessage();
                message.setFrom(from);
                message.setTo(email);
                String url = verify ? verifyUrl : resetUrl;
                message.setSubject(verify ? "Verify your Kharcha email" : "Reset your Kharcha password");
                message.setText("Paste this code in Kharcha within 15 minutes:\n" + code
                    + (url.startsWith("https://") ? "\n" + url + "#token=" + code : ""));
                delivery.send(message);
            });
        } catch (RuntimeException ignored) {
            System.getLogger("auth").log(System.Logger.Level.WARNING, "Recovery mail failed");
        }
    }
}

@RestControllerAdvice
class Errors {
    record ErrorBody(String code, Map<String,String> fields) {}

    @ExceptionHandler(Exception.class)
    ResponseEntity<ErrorBody> handle(Exception error) {
        var fields = new HashMap<String,String>();
        int status = 500;
        String code = "INTERNAL";
        if (error instanceof MethodArgumentNotValidException invalid) {
            invalid.getFieldErrors().forEach(e -> fields.put(e.getField(), e.getDefaultMessage()));
            status = 400;
            code = "INVALID_INPUT";
        } else if (error instanceof org.springframework.http.converter.HttpMessageNotReadableException) {
            status = 400;
            code = "INVALID_INPUT";
        } else if (error instanceof Invalid) {
            status = 401;
            code = "UNAUTHORIZED";
        } else if (error instanceof Duplicate) {
            status = 409;
            code = "LINK_REQUIRED";
        } else if (error instanceof BadReset) {
            status = 400;
            code = "INVALID_RESET";
        } else if (error instanceof AuthController.Limited) {
            status = 429;
            code = "RATE_LIMIT";
        }
        return ResponseEntity.status(status).body(new ErrorBody(code, fields));
    }
}
