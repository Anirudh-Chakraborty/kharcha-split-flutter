# REST contract status

There is no implemented backend or approved endpoint catalog. Candidate operations include viewing a group's expenses, submitting a split and recording repayment. Paths, methods per operation, payloads and versioning await agreement.

For each operation, review resource scope, method semantics, authenticated actor, authorization rule, exact currency representation, validation, success response and error cases with the Flutter consumer. Specify pagination and deterministic ordering for collections. Agree on concurrency preconditions for edits and retry identity for payments.

Distinguish authentication failure, denied access, invalid input and stale writes. Agree on machine-readable errors and field-level feedback without exposing private resource details. Verify the agreed examples against controller tests and client decoding before marking a contract implemented.
