# Architecture

## Current runtime

The Flutter authentication feature talks to a Spring Boot API backed by PostgreSQL. The authenticated shell opens Home and shares a dashboard snapshot across tabs. Profile owns sign-out. The dashboard validates the active session and reads memberships, shares and settlements in one repeatable-read transaction. Flutter renders server totals and separates obligations by group.


## Planned expense write path

A feature widget passes user intent to feature state. A repository maps exact amounts and domain objects to an agreed REST representation. Keep presentation and data code inside the owning feature and share only behavior used across features.

Spring Security authenticates the caller. A REST controller validates and maps the request. A service checks resource permissions, computes splits and coordinates a transaction. Spring Data JPA persists changes in PostgreSQL. The client reconciles its view with the committed result and exposes recoverable errors.

Consult BUSINESS_RULES.md before changing arithmetic, API_CONTRACT.md before integrating clients and DATABASE.md before persistence work.

## Authentication setup

Flutter starts in the auth feature. AuthState serializes actions. AuthRepository keeps access and refresh credentials together in platform secure storage. On startup and resume, GET me validates the session and a 401 triggers one refresh. Network failure allows retry. Sign-out clears local storage even if server revocation fails. A failed remote logout leaves credentials valid until rotation or expiry.

Run the Maven wrapper in backend with Java 24 (source release 17). Supply DB_URL (default jdbc:postgresql://localhost:5432/kharcha_dev), DB_USER (default kharcha_app), DB_PASSWORD if needed and JWT_SECRET (base64 of at least 32 random bytes). Use a persistent secret manager in production. For development run `backend/run-local` from the repository root on every start. Create a trusted, Git-ignored backend/.env.local (mode 600, shell assignments only) with JWT_SECRET (generate once with `openssl rand -base64 32`) and GOOGLE_WEB_CLIENT_ID matching Flutter. Bare Maven and IDE main-class launches do not load it. Run `./mvnw clean verify` against a disposable PostgreSQL database with schema creation permission. Tests use the dedicated kharcha_auth_test schema and leave synthetic rows.

Without a mail host the launcher uses the loopback-only local-inbox profile. Register a unique lowercase address ending in @example.test and paste the code from the matching private backend/.env.inbox file into the app. Recovery uses the same inbox. Other addresses receive nothing. Delete test messages after use. Never deploy this profile or local files.

For Gmail add these assignments to backend/.env.local and restart. Use a dedicated sender with two-step verification and a Google app password (https://support.google.com/accounts/answer/185833). Never use the account password. Production uses Brevo over HTTPS. See [Phase 10](PHASE_10.md).

```sh
SPRING_MAIL_HOST=smtp.gmail.com
SPRING_MAIL_PORT=587
SPRING_MAIL_USERNAME='your-address@gmail.com'
MAIL_FROM="$SPRING_MAIL_USERNAME"
SPRING_MAIL_PASSWORD='replace-with-app-password'
```

For local SMTP, enable verification and recovery with MAIL_FROM, SPRING_MAIL_HOST, SPRING_MAIL_PORT (usually 587), SPRING_MAIL_USERNAME and SPRING_MAIL_PASSWORD. SMTP requires authentication and STARTTLS. With no host or sender configured recovery accepts requests silently and sends nothing. Delivery is asynchronous and best effort. Monitor failures and configure a durable mail queue before relying on retries.

Run Flutter commands in frontend. Android debug defaults to http://10.0.2.2:8080/api/auth. For USB use `adb reverse tcp:8080 tcp:8080` and `flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080/api/auth`. Use an HTTPS API_BASE_URL including /api/auth for release. Keep cleartext confined to trusted debug environments.

Spring Security verifies HS256 access tokens. The current-user service checks the session ID against PostgreSQL. Future protected resources must also check session validity. Limit requests at the trusted edge in production. Current throttling is per JVM, remote address and endpoint per minute (4 per recovery or resend route, 120 profile, 15 otherwise). Shared proxies and multiple replicas require coordinated limits. Disable request body and authorization logging.

### Android release signing

Register `com.anirudhchakraborty.kharcha` as a new Android app in the existing Firebase project. Add SHA-1 and SHA-256 fingerprints for installed builds, check the Android OAuth clients below and download a fresh ignored `frontend/android/app/google-services.json` before building any variant. Check API key restrictions and any App Links associations. The new ID installs separately. Test sign-in, FCM registration and delivery, and widget actions on a fresh install.

When ready, provision an upload keystore outside the checkout. Keep a secure backup. In ignored `frontend/android/key.properties`, set one property per line for `storeFile` (absolute path), `storePassword`, `keyAlias` and `keyPassword`. Release builds require these settings. From frontend, run `flutter build appbundle --release` with the same deployment defines below. Verify the bundle certificate against the upload certificate before distribution.

### Google and email deployment

1. In Google Cloud Console select one project. In Google Auth Platform configure Branding (app name, support and contact email), Audience and test users when testing externally. Use standard openid, email and profile identity scopes.
2. In Clients create an Android OAuth client for package `com.anirudhchakraborty.kharcha` per signing SHA-1. Run `./gradlew :app:signingReport` in frontend/android to obtain SHA-1 and SHA-256 for each variant. For Play distribution register the Play app signing certificate from App integrity. Register a separate client for locally installed release builds if signed differently. Record each Android client ID in deployment configuration. Android selects it via package and certificate automatically.
3. In Clients create a Web application client in that project for the server. No redirect URI is needed for native ID token exchange. Set GOOGLE_WEB_CLIENT_ID in the server environment and pass the identical public ID to Flutter with `flutter run --dart-define=GOOGLE_WEB_CLIENT_ID="$GOOGLE_WEB_CLIENT_ID" --dart-define=API_BASE_URL="$API_BASE_URL"`. Never ship client secrets. Google sign-in uses the web client directly. FCM requires the Firebase configuration below.
4. Spring verifies RS256 using Google's public keys, issuer, audience, expiry and email verification before looking up the immutable subject. Missing audience disables Google. A matching email requires a verified local account and current password with fresh Google authentication. No Google credential is persisted by Kharcha. Session issuance and rotation remain shared.
5. Set MAIL_FROM to a provider-approved address and set BREVO_API_KEY in production. Set VERIFY_URL and RESET_URL to trusted HTTPS landing pages without fragments. Optional links carry the code in the fragment. Keep analytics and third-party scripts off those pages. The app uses copy/paste of the emailed code and does not require a hosted page. Disable mail debug and request body logging. Check delivery using a controlled inbox before rollout.

See [Google ID token verification](https://developers.google.com/identity/gsi/web/guides/verify-google-id-token), [Android signing certificates](https://developers.google.com/android/guides/client-auth) and [Flutter Android setup](https://pub.dev/packages/google_sign_in_android).

## Phase 3 group management

The authenticated dashboard supplies the Groups list and per-group net position. GroupView uses GroupState and GroupRepository for details, previews and mutations. Membership changes reload the shell snapshot. Android handles kharcha://join/<code> in MainActivity. Pasting the link also works. A link starts preview only after sign-in. Joining requires explicit confirmation. Custom schemes have no verified domain ownership. Review verified HTTPS app links before distribution.

Keep the pre-existing startup configuration and dashboard error-handling issues open for separate resolution. Check required runtime settings including JWT_SECRET and the API base URL at startup. Review dashboard session recovery and error presentation independently of group requests.
