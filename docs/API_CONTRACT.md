# REST contract status

See Phase 4 for shared bills. See Phase 6 for repayments.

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

## Phase 2 dashboard

GET /api/dashboard with Bearer access token and no caller ID. Validate JWT and active session (401 UNAUTHORIZED). Return 200 JSON with integer INR owePaise, owedPaise and netPaise (owed minus owe), plus these complete arrays for the current member. New accounts receive three zeros and empty arrays.

- groups contains groupId and groupName in name then ID order.
- debts contains groupId, personId, personName and signed amountPaise (positive receivable), ordered by group and person IDs. Resolve group names via groups. Exclude zero pairs.
- pending contains id, groupId, personId, personName, amountPaise and incoming (true when awaiting your confirmation), newest first then ID. These records also drive reminders.

No pagination for this snapshot. No writes. Unexpected failures return 500 INTERNAL. Retry once after session refresh on 401 and never substitute zeros for errors.

## Phase 3 groups

Bearer session required under /api/groups. GET collection returns {groups:[{groupId,groupName}]} ordered as dashboard. GET /{id} returns groupId, groupName, admin (caller), members (id, fullName, admin, self ordered by name then ID), nullable code and link. Collections are complete. POST collection {name} (trimmed, 1–100) returns details. POST /preview {code} returns groupName, creatorName and memberCount only. POST /join {code} returns details. POST /{id}/revoke and /{id}/regenerate require creator and return updated details. POST /{id}/leave returns 204. Other successes 200. Invalid inputs 400, expired session 401, forbidden 403, invalid/revoked invitation 404, duplicate membership or blocked leave 409. Never put invitation credentials in API URLs.

## Phase 4 shared bills

Bearer session, active member, /api/groups/{group}/bills. GET returns {bills:[...]} with complete live details by date descending then ID. GET /{id} returns one. POST creates with client UUID id, version 0, amountPaise integer, description, date (ISO), payerId, optional merchant/paymentMode/note, method EQUAL or PERCENTAGE and participants [{id,points}] with unit weights or basis points totaling 10000. POST /{id}/edit replaces with current version and matching ID. POST /{id}/delete takes {version}. Creator only for changes. Success 200, deletion returns {}. Details include creatorId, payerName and calculated participant amountPaise and name. Invalid 400, session 401, denied 403, missing 404, stale version, reused ID or protected obligations 409.

Implementation choices pending review include two decimal percentage precision, rejecting duplicate creates by bill ID, and blocking changes involving former members. All writes lock ledger_group and snapshot the result into bill_revision. Settlement writes follow Phase 6.

## Phase 5 read contract

Authenticated GET /api/balances and /api/groups/{groupId}/balances return the dashboard shape for the current member across active groups or one active group. GET /api/groups/{groupId}/balances/{personId} requires another active member of that group. Returns groupId, personId, personName, amountPaise and entries (id, kind BILL or CONFIRMED, description, entryDate ISO date in UTC for confirmations, delta signed paise). Positive means receivable. Entries sum to amountPaise. Pending requests remain separate. Invalid membership or self lookup returns 403.

## Phase 6
Authenticated under /api/groups. GET and POST /receiving-upi use {upiId}. GET /{group}/receiving-upi/{person} returns the active peer address or empty string. GET /settlements returns personal history in payments. POST /{group}/settlements takes {id,receiverId,amountPaise} with a stable UUID per declaration. POST /{group}/settlements/{id} takes {status,reason} with CONFIRMED, REJECTED (reason required) or CANCELLED. Identical retries return current status. Conflicts return 409.

## Phase 7
Authenticated /api/inbox GET returns events (id, actor, groupName, kind, amountPaise, occurredAt, seen) and pushEnabled for the session owner. POST /{id}/read takes {seen}, /profile takes {fullName,pushEnabled}, /device takes {token,binding} with an opaque device binding UUID. POST /{group}/remind/{payer} checks current unreserved debt and a 24-hour cooldown per directed pair and group (429). Writes return {}. Sign-out revokes registrations. Existing UPI and payment decision endpoints remain unchanged.

## Phase 8
POST /api/groups/{group}/bills/sync takes the Phase 4 create body with its UUID as persistent key. Returns 200 {id} on commit or matching replay by the same active creator in the same group, including after subsequent edits or soft deletion. Changed input or other key collision returns 409. Existing validation and access errors apply.

GET /health is public and returns HTTP 200 with plain text OK for process liveness only.
