# PostgreSQL planning

The financial schema remains open. Membership, expenses, participant shares and settlements are candidate persistence concerns. Decide ownership, keys, currency scale, retention and edit history before defining tables.

Use consistent snake_case identifiers, explicit foreign keys and reviewed versioned migrations. Choose bounded integer minor units or exact NUMERIC with documented precision. Use uniqueness for duplicate participation and replay identity. Select indexes from access patterns and confirm plans with representative data.

Enforce aggregate conservation in the service transaction with locking or optimistic conflict detection covering all competing writes. A row-level check alone cannot validate a sum across shares. Verify rollback, concurrent settlement attempts, migration of existing data and consistency after retry.

## Authentication

Flyway V1__authentication.sql adds app_user with UUID primary key, unique normalized email, full name, salted PBKDF2 password hash and one active session UUID. Unique SHA-256 digests index 256-bit random refresh and recovery credentials. Paired timestamp checks enforce consistent nulls. Access JWTs last 15 minutes, refresh credentials 30 days from rotation and reset codes 15 minutes from issue. Issuance replaces the previous digest. Pessimistic row locks serialize rotation, logout and reset. Reset consumes the code and clears the session atomically. Registration uses ON CONFLICT for duplicate email. Hibernate validates mappings at startup and Flyway clean is disabled. Review forward migrations before deployment.
