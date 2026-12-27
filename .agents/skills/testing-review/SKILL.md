---
name: testing-review
description: Review a Kharcha change and select checks for its financial, UI and authorization risks.
---

# testing-review

1. Inspect the diff and trace changed behavior through its normal entry point. Identify which evidence is required for client, service, database or docs changes.
2. For Flutter run flutter analyze and flutter test in frontend/. For server changes use the repository build wrapper once available. Include denied writes, retries and rollback for financial mutations.
3. Check documentation against implementation and approvals. Report commands, outcomes, untested paths and git status --short. Keep unrelated working tree edits intact.
