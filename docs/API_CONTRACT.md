# REST contract status

Financial endpoints are pending. Candidate operations include viewing a group's expenses, submitting a split and recording repayment. Paths, methods per operation, payloads and versioning await agreement.

For each operation, review resource scope, method semantics, authenticated actor, authorization rule, exact currency representation, validation, success response and error cases with the Flutter consumer. Specify pagination and deterministic ordering for collections. Agree on concurrency preconditions for edits and retry identity for payments.

Distinguish authentication failure, denied access, invalid input and stale writes. Agree on machine-readable errors and field-level feedback without exposing private resource details. Verify the agreed examples against controller tests and client decoding before marking a contract implemented.

## Phase 1.1 authentication

The following JSON contract is implemented by Flutter and Spring Boot and awaits review. All paths use /api/auth. Send trimmed email addresses. The server lowercases email (maximum 254 characters). New passwords require 12–128 characters. Session responses contain user (id UUID, fullName, email), accessToken and refreshToken.

| Method and path | Input | Result |
|---|---|---|
| POST /register | fullName (1–100), email, password | 202 empty, including duplicates |
| POST /verify-email | token, password | 204 or 400 INVALID_RESET for invalid, expired or used proof |
| POST /resend-verification | email | 202 empty regardless of eligibility |
| POST /google | idToken | 200 session, 401 or 409 LINK_REQUIRED for a verified Google identity with an existing email |
| POST /google/link | idToken, password | 200 session or 401 |
| POST /login | email, password | 200 session or 401 including unverified accounts |
| GET /me | Authorization Bearer accessToken | 200 user or 401 |
| POST /refresh | refreshToken | 200 replacement session or 401 |
| POST /logout | refreshToken | 204 even if already revoked |
| POST /forgot-password | email | 202 empty for known and unknown addresses |
| POST /reset-password | token, password | 204 or 400 INVALID_RESET |

Errors carry code and fields (field names mapped to validation messages). Other codes include INVALID_INPUT (400), UNAUTHORIZED (401), RATE_LIMIT (429) and INTERNAL (500). No reset code is returned. A new login or refresh replaces the account’s only session. Concurrent refresh has one winner. A lost rotation response may require signing in again.
