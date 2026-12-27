---
name: expense-settlement
description: Implement deterministic Kharcha splits, balances and settlement writes.
---

# expense-settlement

1. Apply docs/BUSINESS_RULES.md. Normalize to currency minor units, validate participants and currency, then calculate exact quotas from integer weights.
2. Distribute leftovers by descending fractional remainder and stable participant ID. Recompute balances on the server and verify permission and outstanding amounts inside the transaction.
3. Test a one-unit three-way split, tied fractions in shuffled input, oversized precision, duplicate submission and competing settlements. Assert conservation by currency after every write.
