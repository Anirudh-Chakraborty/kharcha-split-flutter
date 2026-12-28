# Architecture

## Current runtime

The Flutter authentication feature talks to a Spring Boot API backed by PostgreSQL. The authenticated shell currently supports sign-out.


## Planned expense write path

A feature widget passes user intent to feature state. A repository maps exact amounts and domain objects to an agreed REST representation. Keep presentation and data code inside the owning feature and share only behavior used across features.

Spring Security authenticates the caller. A REST controller validates and maps the request. A service checks resource permissions, computes splits and coordinates a transaction. Spring Data JPA persists changes in PostgreSQL. The client reconciles its view with the committed result and exposes recoverable errors.

Consult BUSINESS_RULES.md before changing arithmetic, API_CONTRACT.md before integrating clients and DATABASE.md before persistence work.

## Authentication setup

Flutter starts in the auth feature. AuthState serializes actions. AuthRepository keeps access and refresh credentials together in platform secure storage. On startup and resume, GET me validates the session and a 401 triggers one refresh. Network failure allows retry. Sign-out clears local storage even if server revocation fails. A failed remote logout leaves credentials valid until rotation or expiry.

Run the Maven wrapper in backend with Java 24 (source release 17). Supply DB_URL (default jdbc:postgresql://localhost:5432/kharcha_dev), DB_USER (default kharcha_app), DB_PASSWORD if needed and JWT_SECRET (base64 of at least 32 random bytes). Use a persistent secret manager in production. For an ephemeral local key run `JWT_SECRET="$(openssl rand -base64 32)" ./mvnw spring-boot:run -Dspring-boot.run.arguments=--server.address=127.0.0.1`. Run `./mvnw clean verify` against a disposable PostgreSQL database with schema creation permission. Tests use the dedicated kharcha_auth_test schema and leave synthetic rows.

Enable recovery with MAIL_FROM, SPRING_MAIL_HOST, SPRING_MAIL_PORT (usually 587), SPRING_MAIL_USERNAME and SPRING_MAIL_PASSWORD. SMTP requires authentication and STARTTLS. With no host or sender configured recovery accepts requests silently and sends nothing. Delivery is asynchronous and best effort. Monitor failures and configure a durable mail queue before relying on retries.

Run Flutter commands in frontend. Android debug defaults to http://10.0.2.2:8080/api/auth. For USB use `adb reverse tcp:8080 tcp:8080` and `flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080/api/auth`. Use an HTTPS API_BASE_URL including /api/auth for release. Keep cleartext confined to trusted debug environments.

Spring Security verifies HS256 access tokens. The current-user service checks the session ID against PostgreSQL. Future protected resources must also check session validity. Limit requests at the trusted edge in production. Current throttling is per JVM, remote address and endpoint per minute (4 recovery, 120 profile, 15 otherwise). Shared proxies and multiple replicas require coordinated limits. Disable request body and authorization logging.
