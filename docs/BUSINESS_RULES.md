# Financial rules for implementation

Represent each amount with a currency and exact decimal value or integer minor units. Validate against the currency scale before conversion. Reject excess precision, mixed currencies within a split, duplicate participants and nonpositive expense totals. Keep balances separate per currency.

For equal shares use unit weights. For an approved weighted split use nonnegative integer weights with a positive sum. In minor units multiply the expense by each weight and divide by total weight using exact integer quotient and remainder. Allocate each floor share, then give one unit to each of the largest remainders until the total is exhausted. Break ties by ascending canonical participant ID in bytewise order. Use sufficiently wide intermediates. For 100 units shared equally by A, B and C, allocate 34, 33 and 33 even when request order changes. Explicit shares must already sum exactly.

Credit the payer and debit participants for their shares. Net balances must sum to zero per group and currency. A repayment from debtor to creditor increases the debtor's net balance and decreases the creditor's by the same amount.

Resolve the actor server-side. Require membership and an approved action-specific permission before any expense edit or settlement. Deny unspecified rights. Recheck balances and permissions under a consistent write transaction. Reject stale edits and repayments beyond the outstanding obligation. Apply a mutation and its financial effects atomically. Deduplicate retried settlements with a persistent operation identity and reject reuse with different input. Test concurrent writes and rollback. These are implementation requirements for the planned service.
