---
name: spring-boot
description: Implement Kharcha REST use cases with Spring Security, services and Spring Data JPA.
---

# spring-boot

1. Begin after backend initialization and contract approval. Map a validated DTO to a service command and get the actor from the security context.
2. Authorize the operation against the persisted group and expense. Apply mutations in one service transaction. Use explicit conflict handling for stale writes and return sanitized errors through centralized exception mapping.
3. Test success, invalid input, anonymous access, cross-group identifiers, insufficient permissions and rollback after a persistence failure.
