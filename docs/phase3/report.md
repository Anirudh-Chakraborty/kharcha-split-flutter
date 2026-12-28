# Journey: Phase 3 group management
**Result:** passed on emulator-5554 with the Flutter integration driver, local Spring Boot and PostgreSQL.

## Scope

The authenticated Groups tab and Home group cards use the live dashboard snapshot. Creation assigns the creator as admin. The shared create/join route includes preview and confirmation. Details and settings show current members, role, code and link. Android can copy or share invitations. Only creators can revoke or replace them. Members can leave once every pair and pending request clears. Membership writes reload the dashboard. No migrations or financial writes were added.

## Verification

- Backend ./mvnw -o verify passed 13 tests. Coverage includes validation, unauthenticated and nonmember requests, creator and member permissions, invalid and revoked codes, concurrent duplicate joins, cleared and blocked exit, rejoining, logout and rollback on duplicate invitation hash.
- Flutter analyze --no-pub passed. Flutter test --no-pub passed 11 tests including preview invalidation and retry.
- Debug APK built. Flutter drive used two disposable accounts registered on the isolated kharcha_phase3_emu schema, marked verified directly in PostgreSQL. The test authenticated through the real login API. It created a group, tapped copy, revoked and regenerated, switched accounts, entered the new link, previewed, joined, inspected membership and left. The refreshed Groups tab was empty. PostgreSQL retained one active and one departed membership. Both displayed codes have been revoked.
- The isolated API ran on loopback port 8093 and was stopped after testing. The existing port 8080 service was left alone. For another run use the Flutter drive target integration_test/groups_test.dart and driver test_driver/groups.dart with API_BASE_URL, GROUP_ADMIN, GROUP_MEMBER and GROUP_TEST_PASSWORD supplied as Dart defines for fresh disposable users only. Do not distribute the test APK.
- Git whitespace checks passed. No changes staged, committed or pushed.

## Screenshots

[Groups](overview.png) · [Created](created.png) · [Preview](preview.png) · [Details](details.png) · [Members](members.png) · [Confirmation](leave.png) · [After exit](left.png)

## API and files

[API contract](../API_CONTRACT.md) documents GET /api/groups and /api/groups/{id}, POST /api/groups, /api/groups/preview, /api/groups/join and /api/groups/{id}/revoke, /regenerate and /leave.

- Backend main package com.kharcha.kharcha changed auth/AuthService.java, auth/Security.java and dashboard/DashboardRepository.java. Added groups/GroupController.java, GroupService.java and GroupRepository.java. Tests added auth/GroupTests.java and groups/GroupRollbackTests.java.
- Flutter changed lib/features/auth/repository.dart, dashboard/dashboard.dart and dashboard/shell.dart. Added groups/repository.dart, state.dart and view.dart. Android changed AndroidManifest.xml and MainActivity.kt. Test changes include pubspec.yaml, pubspec.lock, test/groups_test.dart, integration_test/groups_test.dart and test_driver/groups.dart.
- Updated [architecture](../ARCHITECTURE.md), [database](../DATABASE.md), [roadmap](../ROADMAP.md), API contract and [navigation evidence](../../design/NAVIGATION.md).

## Review items

Creator exit is blocked pending an ownership succession decision. The server issues 20-character codes after creation. Android custom-scheme links require the app. External share delivery, clipboard contents, OS link dispatch, SMTP, exact visual parity, simultaneous revoke versus join, and large-text group layouts remain unverified. No approved Figma interaction graph was supplied. Keep existing startup configuration and dashboard error-handling issues open. Shared bills and settlement features remain deferred.
