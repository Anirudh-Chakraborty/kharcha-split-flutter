# Phase 10 deployment preparation

No deployment yet. Use a Singapore Render Docker web service rooted at backend with Dockerfile and build context relative to that root. Keep the image command. It activates prod, binds all interfaces on Render's PORT (fallback 10000) and runs as UID 10001. Use GET /health for liveness only. A 200 OK body contains no environment or database details. The local launcher and DB_URL defaults remain for development.

## Render settings

- NEON_POOLED_HOST and NEON_DIRECT_HOST are bare hostnames for the same Singapore Neon PostgreSQL 17 branch. Only the first contains -pooler. Both use kharcha on 5432 with verify-full and Java trust roots.
- DB_USER and DB_PASSWORD are the raw Neon role and password. The same role must have migration permissions. Startup runs Flyway via the direct host before Hibernate validation. Review migrations and backup/restore readiness before first launch. Do not point tests at Neon.
- JWT_SECRET is a stable base64 encoding of at least 32 random bytes.
- GOOGLE_WEB_CLIENT_ID must match the Android client's web audience.
- GOOGLE_APPLICATION_CREDENTIALS points to /etc/secrets/service-account.json. Supply that file via Render secret files with FCM send access to kharcha-519108.
- SPRING_MAIL_HOST, SPRING_MAIL_PORT, SPRING_MAIL_USERNAME, SPRING_MAIL_PASSWORD and MAIL_FROM configure authenticated STARTTLS and a verified sender. Render free services block 587, 465 and 25. Choose an accessible STARTTLS port or plan.
- VERIFY_URL and RESET_URL are optional trusted HTTPS landing pages without fragments. Omit for copy/paste codes.

Keep credentials outside the checkout. Avoid Spring datasource, Flyway or profile overrides. Missing Google, sender or push settings can leave features unavailable even with healthy probes.

## Verification before rollout

Run ./mvnw clean verify in backend against disposable local PostgreSQL. Build with docker build -t kharcha-backend . there and smoke-test with isolated TLS PostgreSQL before authorizing deployment. Check anonymous health, denied protected routes, Google login, email and push on controlled accounts. Review proxy rate limits before public traffic.
