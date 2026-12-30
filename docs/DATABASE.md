# PostgreSQL planning

V3 adds ledger_group and group_member (creator must belong), group_invitation with revocation, shared_bill and bill_share, bill_revision, settlement_request, notification, device_token and idempotency_record. All money is BIGINT INR paise. Composite membership references constrain parties to their groups. Preserve historical memberships. Future writes lock affected groups, validate share totals and reservations, append history and deduplicate by actor and key atomically.

Use consistent snake_case identifiers, explicit foreign keys and reviewed versioned migrations. Use uniqueness for duplicate participation and replay identity. Select indexes from access patterns and confirm plans with representative data.

Enforce aggregate conservation in the service transaction with locking or optimistic conflict detection covering all competing writes. A row-level check alone cannot validate a sum across shares. Verify rollback, concurrent settlement attempts, migration of existing data and consistency after retry.

## Authentication

Flyway V1__authentication.sql adds app_user with UUID primary key, unique normalized email, full name, originally salted PBKDF2 password hash and one active session UUID. Unique SHA-256 digests index 256-bit random refresh and recovery credentials. Paired timestamp checks enforce consistent nulls. Access JWTs last 15 minutes, refresh credentials 30 days from rotation and reset codes 15 minutes from issue. Issuance replaces the previous digest. Pessimistic row locks serialize rotation, logout and reset. Reset consumes the code and clears the session atomically. Registration uses ON CONFLICT for duplicate email. Hibernate validates mappings at startup and Flyway clean is disabled. Review forward migrations before deployment.

V2__google_and_email.sql preserves V1 rows and sessions. Existing addresses start unverified and require verification or password reset before fresh password login. Password hashes become nullable only when a unique Google subject is present. Google accounts require verified email. New passwords use BCrypt cost 12 over a SHA-256 hex digest to cover the full password length. Legacy PBKDF2 upgrades on successful login. Verification uses a separate unique digest and paired expiry with the same randomness, lifetime, replacement and row locking as reset. Reset verifies the mailbox, invalidates verification and revokes the session. Google-only accounts cannot request password resets.

Phase 3 uses V3 unchanged. Mutations lock ledger_group before membership or invitation changes, including a fresh lookup after waiting on an invitation join. Creation inserts both sides of the deferred creator reference. Leaving sets left_at. Rejoining clears it and retains the original joined_at. The creator remains admin pending a succession decision. Exit checks reuse dashboard nonzero pairs and pending requests. Future financial writers must take the same group lock.

Invitation IDs are private random UUID seeds. The server derives a stable 20-character uppercase hex code from a domain-prefixed seed and looks up its SHA-256 hash using the V3 unique constraint. Treat database access and backups as sensitive since possession of the seed enables code recovery. Rotation revokes active rows and inserts the replacement in one transaction.

Phase 4 reuses V3 unchanged. Bill writes lock ledger_group before membership and version checks. Read current shares from bill_share, excluding deleted bills through shared_bill. Revisions store full JSON snapshots including participant amounts and the deletion timestamp. Phase 6 protects pending reservations only. Confirmed repayments remain immutable inputs to the signed pair balance, allowing later bills in either direction. The dashboard derives balances directly from committed shares.

Phase 6 adds nullable app_user.receiving_upi in V4. Settlement writes lock ledger_group before validating membership and coverage. The V3 settlement primary key identifies one declaration. Conditional updates from PENDING serialize decisions and retain the resolution time and rejection reason.

## V5 activity
Publish membership, revision and settlement history inside the source transaction. Uniqueness on recipient and event key deduplicates replays. Existing events are marked read without push. Active membership gates inbox reads. Reminder inserts share the group lock with financial writes and use unreserved integer paise. The queued partial index supports claiming batches without blocking other workers. A claim consumes the push attempt, so a network outage or process failure can lose the push while retaining Activity.

V6 adds nullable shared_bill.sync_request for Phase 8. Existing rows remain null. Group locking serializes replays and the bill primary key prevents cross-group collisions. The original typed request is retained as private JSONB through edits and soft deletes. It is compared under the creator and group scope and never included in ledger responses.
