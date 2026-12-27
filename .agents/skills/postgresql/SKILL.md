---
name: postgresql
description: Design and verify PostgreSQL changes for Kharcha expenses and settlements.
---

# postgresql

1. Review docs/DATABASE.md and the approved use case. Specify currency precision, relational invariants and expected queries before proposing a migration.
2. Use explicit foreign keys, uniqueness and check constraints. Enforce cross-row split totals within the write transaction. Choose locking or version checks based on the competing writers.
3. Apply migrations to an empty and representative existing test database. Exercise constraint failures and competing transactions. Inspect query plans for common group lookups.
