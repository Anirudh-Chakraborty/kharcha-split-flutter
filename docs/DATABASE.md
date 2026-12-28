# PostgreSQL planning

V3 adds ledger_group and group_member (creator must belong), group_invitation with revocation, shared_bill and bill_share, bill_revision, settlement_request, notification, device_token and idempotency_record. All money is BIGINT INR paise. Composite membership references constrain parties to their groups. Preserve historical memberships. Future writes lock affected groups, validate share totals and reservations, append history and deduplicate by actor and key atomically.

Use consistent snake_case identifiers, explicit foreign keys and reviewed versioned migrations. Use uniqueness for duplicate participation and replay identity. Select indexes from access patterns and confirm plans with representative data.

Enforce aggregate conservation in the service transaction with locking or optimistic conflict detection covering all competing writes. A row-level check alone cannot validate a sum across shares. Verify rollback, concurrent settlement attempts, migration of existing data and consistency after retry.

## Authentication

Flyway V1__authentication.sql adds app_user with UUID primary key, unique normalized email, full name, originally salted PBKDF2 password hash and one active session UUID. Unique SHA-256 digests index 256-bit random refresh and recovery credentials. Paired timestamp checks enforce consistent nulls. Access JWTs last 15 minutes, refresh credentials 30 days from rotation and reset codes 15 minutes from issue. Issuance replaces the previous digest. Pessimistic row locks serialize rotation, logout and reset. Reset consumes the code and clears the session atomically. Registration uses ON CONFLICT for duplicate email. Hibernate validates mappings at startup and Flyway clean is disabled. Review forward migrations before deployment.

V2__google_and_email.sql preserves V1 rows and sessions. Existing addresses start unverified and require verification or password reset before fresh password login. Password hashes become nullable only when a unique Google subject is present. Google accounts require verified email. New passwords use BCrypt cost 12 over a SHA-256 hex digest to cover the full password length. Legacy PBKDF2 upgrades on successful login. Verification uses a separate unique digest and paired expiry with the same randomness, lifetime, replacement and row locking as reset. Reset verifies the mailbox, invalidates verification and revokes the session. Google-only accounts cannot request password resets.
