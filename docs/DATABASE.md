# PostgreSQL planning

The repository has no database migrations or finalized schema. Membership, expenses, participant shares and settlements are candidate persistence concerns. Decide ownership, keys, currency scale, retention and edit history before defining tables.

Use consistent snake_case identifiers, explicit foreign keys and reviewed versioned migrations. Choose bounded integer minor units or exact NUMERIC with documented precision. Use uniqueness for duplicate participation and replay identity. Select indexes from access patterns and confirm plans with representative data.

Enforce aggregate conservation in the service transaction with locking or optimistic conflict detection covering all competing writes. A row-level check alone cannot validate a sum across shares. Verify rollback, concurrent settlement attempts, migration of existing data and consistency after retry.
