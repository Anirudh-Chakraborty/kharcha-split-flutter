# Financial rules for implementation

Owner decisions resolve the open items in [V1](PRODUCT_SPECIFICATION.docx). Android uses light mode only. Account deletion is deferred to V2. Exclude personal ledgers, budgets, monthly spending totals, charts, categories, advanced analytics, ghost users, additional currencies and platforms, and payment processing.

The creator administers the group. Invitations remain valid until explicitly revoked. Only registered members may participate. Leaving requires every pairwise obligation and pending request to be cleared. Only the original bill creator may edit or delete it. Keep revisions and audit history.

Use integer INR paise everywhere. Reject malformed amounts, excess precision, nonpositive totals, duplicate or nonmember participants. Allow equal or percentage splits totaling 100% only. Exclude custom rupee amounts.

For equal shares use unit weights. For an exact percentage split use nonnegative integer weights with a positive sum. In minor units multiply the expense by each weight and divide by total weight using exact integer quotient and remainder. Allocate each floor share, then give one unit to each of the largest remainders until the total is exhausted. Break ties by ascending canonical participant ID in bytewise order. Use sufficiently wide intermediates. For 100 units shared equally by A, B and C, allocate 34, 33 and 33 even when request order changes.

Participants owe their shares directly to the payer, excluding self. Offset opposing debts only for the same pair in the same group. Never simplify across members or groups. Dashboard net is informational.

UPI only hands off externally. Opening or returning never confirms payment. Explicitly reporting payment reserves up to the outstanding amount less other pending reservations. Partial repayments are allowed. Pending requests never expire or reduce debt. Payers may cancel pending requests. Only the intended receiver may reject (record reason) or confirm. Cancellation and rejection release the reservation. Confirmation reduces debt exactly once. Retain parties, group, amount, timestamps and status. Never silently modify or delete confirmed repayments. Recalculate affected pairs under lock before changing a bill and block changes that invalidate pending reservations until resolved.

Resolve the actor server-side. Require membership and an approved action-specific permission before any expense edit or settlement. Deny unspecified rights. Recheck balances and permissions under a consistent write transaction. Reject stale edits and repayments beyond the outstanding obligation. Apply a mutation and its financial effects atomically. Deduplicate retried settlements with a persistent operation identity and reject reuse with different input. Test concurrent writes and rollback. These are implementation requirements for the planned service.
