# Phase 10 deployment preparation

No deployment performed. Create a Singapore Render Free Docker web service with root directory `backend`, Dockerfile `./Dockerfile`, build context `.` and health check path `/health`. Keep the image command. It selects `prod`, runs as UID 10001 and listens on 0.0.0.0 using Render's PORT (default 10000). Anonymous GET /health returns 200 OK for liveness only.

## Required Render environment variables

Set these nine variables for the full feature set. Keep values outside Git.

| Name | Value |
| --- | --- |
| NEON_POOLED_HOST | Bare Singapore Neon pooled hostname containing `-pooler` |
| NEON_DIRECT_HOST | Bare direct hostname for the same branch without `-pooler` |
| DB_USER | Neon role with application and schema migration privileges |
| DB_PASSWORD | Raw password for that role |
| JWT_SECRET | Stable standard Base64 encoding of at least 32 random bytes for HS256 |
| GOOGLE_WEB_CLIENT_ID | OAuth web client ID matching the Android sign-in audience |
| GOOGLE_APPLICATION_CREDENTIALS | `/etc/secrets/service-account.json` |
| BREVO_API_KEY | Brevo transactional API key stored as a secret |
| MAIL_FROM | Bare email address verified for sending in Brevo |

Add a Render secret file named `service-account.json` containing Google application credentials with FCM send access to `kharcha-519108`. Google login checks issuer, audience, expiry and verified email. A missing audience disables login via Google. FCM obtains credentials on demand. Health does not verify either integration.

Optional VERIFY_URL and RESET_URL must be trusted HTTPS landing pages without fragments. Omit both for copy/paste codes. Leave PORT to Render. Do not set SMTP, DB_URL, datasource, Flyway or profile overrides.

## Production checks

- The production sender requires both mail settings at startup. It posts JSON to [Brevo](https://developers.brevo.com/reference/send-transac-email) at `https://api.brevo.com/v3/smtp/email` using the api-key header. Connection and request timeouts are 5 and 10 seconds. HTTP 201 means accepted. Delivery remains asynchronous and best effort. Errors produce a generic warning. Keep HTTP header and body tracing off. Local SMTP and loopback-only local-inbox remain development options.
- The backend Docker context allowlist covers the wrapper, POM, main Java sources, two properties files and SQL migrations. It excludes local credentials, inbox, tests and build outputs. Both image stages use Temurin 21 with Maven release 17. Heap is capped at 50% (about 256 MB under 512 MB) with two JVM-visible CPUs. Native allocations, threads and metaspace also count toward Render memory.
- Both PostgreSQL URLs use database `kharcha`, port 5432, sslmode=verify-full and Java trust roots. Hikari uses the pooled host with 0 idle minimum and 5 connections maximum. Flyway uses the direct host with clean disabled. Hibernate validates the migrated schema.

## Local verification on 2027-01-01

- Java 21.0.11 and disposable PostgreSQL 17, `./mvnw -B -ntp clean verify` in backend. All 22 tests passed with zero skips. Flyway applied V1–V6 to an empty test schema. Coverage includes public health and denied routes, validation, token expiry, verification and password reset, rollback and concurrent writes. Loopback HTTP tests checked Brevo headers, JSON, acceptance and sanitized rejection with synthetic data.
- Packaged prod JAR started with a 256 MB heap and two visible CPUs, dummy secrets and local PostgreSQL URL overrides. GET /health returned OK and anonymous GET /api/auth/me returned 401. One idle RSS sample was about 272 MiB. This excludes Neon TLS, load testing and container limits.
- Docker CLI unavailable. Image build and container memory checks remain pending.

## Before deployment

Run `docker build -t kharcha-backend .` from backend on a Docker host. Smoke-test the image under a 512 MB limit and measure peak memory under load. Verify TLS and migration permissions against an isolated Neon branch, review existing schema history and confirm backup and restore readiness. Confirm the Render secret file and all nine settings. Test Google sign-in, both Brevo flows and FCM using controlled accounts. Review proxy rate limits before public traffic.

### Android startup

The splash screen checks anonymous GET /health before session validation. A 200 response containing OK indicates process liveness. Unready responses are polled every three seconds within a 120-second window. A connection failure can end the wait early. If unavailable, a cached profile opens offline, otherwise Retry starts a fresh window. This polling never replays writes.
