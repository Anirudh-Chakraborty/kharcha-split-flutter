---
name: flutter-architecture
description: Structure Flutter feature state, repositories and data boundaries in Kharcha.
---

# flutter-architecture

1. Trace the user action from a widget to the state owner and repository. Introduce only the layers the feature needs under frontend/lib/features/<feature>/.
2. Keep split arithmetic pure and testable. Map transport payloads at the data boundary. Model pending writes and failures explicitly and prevent stale responses from replacing current state.
3. Test transitions with a fake repository, including a failed write followed by retry. Run the affected widget tests and flutter analyze.
