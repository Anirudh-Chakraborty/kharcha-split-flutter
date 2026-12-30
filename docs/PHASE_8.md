# Phase 8

Deploy the backend with Flyway V6 before installing the client. New shared bills use the authenticated sync route in [API_CONTRACT.md](API_CONTRACT.md). Edits, deletion and settlements still require a connection.

## Offline behavior

Sign in online and let the dashboard and group details load. Group and member data must already exist on the device. Secure storage holds the session profile, last confirmed dashboard, member snapshots and bill records by account ID. A network failure can restore the saved session locally. The server still validates authorization on every write. Logout keeps pending records for the original account.

Add Bill writes the draft with its UUID before transmission. Profile → Offline Bill Queue shows device records. Pending items retry on dashboard startup, resume and every 25 seconds while the Flutter runtime is active. Android can suspend the timer. There is no worker after process death. Reopen the app to resume. Server rejections require review and manual retry. Discard only stops local retries. Check history if a response was lost. Synchronized records remain on device. Only server dashboard responses populate balances.

## Android widget

Use Profile → Add widget or the launcher picker. Anyone viewing the home screen can see these amounts. The native provider stores formatted dashboard totals and update time in private app preferences. Dashboard refreshes publish updates, including after synchronization. Failed network loads mark the snapshot stale. Scheduled launcher redraws mark data at least 30 minutes old stale and may be delayed by Android. Logout and account replacement clear the snapshot.

## Verification

- Maven wrapper test suite passed 19 tests against PostgreSQL. The new service test covers invalid participants, unauthorized membership, simultaneous identical deliveries, conflicting input and creator isolation.
- Flutter analysis passed and the debug APK built. On Android 16 API 36 the installed widget appeared in the launcher picker, was placed on Home, showed the empty state, then displayed cached owed, owing, net and update time. Add Bill opened group selection and Open Kharcha resumed the app.
- Flutter passed 19 tests. The offline test uses mock secure storage and HTTP, recreates the repository, switches accounts and simulates disconnection, server failure, retry, success and rejection. A widget test exercises queue display and discard confirmation at 390 × 884.
- Unverified on device are offline process restart, real reconnect and replay against the upgraded server, stale timing, logout and account switching. No signed release, production migration or physical device checks were performed.

DEF-004 and DEF-005 remain in Phase 9.
