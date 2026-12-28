# Working on Kharcha

Run Git commands at the monorepo root and Flutter commands in `frontend/`. The Flutter client uses the Spring Boot authentication API in `backend/`. Consult [architecture](docs/ARCHITECTURE.md) for planned boundaries and [roadmap](docs/ROADMAP.md) for implementation status.

Use docs/PRODUCT_SPECIFICATION.docx and the final owner decisions in docs/BUSINESS_RULES.md. V1 is exclusively a light-mode Android group ledger. Use integer INR paise throughout. Deferred designs do not authorize features.

## Feature work

- Organize Flutter code by feature. Keep rendering, state transitions and data access distinct. Extract shared controls when screens reuse behavior. Present amounts using currency-aware formatting and expose accessible labels for controls and amounts.
- In Spring Boot, validate request DTOs in controllers, enforce resource permissions and transaction boundaries in services, and isolate Spring Data JPA queries in repositories. Keep entities internal.
- Follow [database conventions](docs/DATABASE.md) for reviewed migrations, relational constraints and concurrent writes. Agree on [REST contracts](docs/API_CONTRACT.md) with both consumers before implementing them.
- Authenticate JWTs through Spring Security. Derive identity from the validated principal and check group membership and action-specific permissions on each protected resource. Validate nested identifiers against their parent group.
- Apply [business rules](docs/BUSINESS_RULES.md) on the server. Use exact arithmetic at every boundary. Treat expense, splits and balance effects as one transaction.
- Validate malformed input, currency precision, duplicate participants and conflicting versions before applying changes. Return actionable field errors and safe messages. Keep stack traces, credentials, tokens and private expense details out of client errors and logs.

## Design and tools

Use the matching workflow in `.agents/skills/`. Inspect Stitch screens and Figma frames or prototype links read-only when implementing approved designs. Preserve project and node IDs. Record missing tokens, states and transitions in `design/` and seek a design decision before presenting them as approved. Use GitHub MCP for requested repository context. Keep verified MCP configuration intact. Store secrets in the environment or a managed secret store and exclude local credential files from Git.

## Review and handoff

Inspect status before editing. Scope branches and diffs to the requested change. Run Flutter analysis and relevant widget tests for client changes. For backend work include validation, authorization, transaction rollback and concurrency tests. Review staged content for secrets and unintended generated files. Commit, push or publish only when requested. Update affected docs with the code and distinguish observed behavior, accepted requirements and open decisions.
