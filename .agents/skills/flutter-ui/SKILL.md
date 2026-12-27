---
name: flutter-ui
description: Implement or review a Kharcha Flutter screen from approved design evidence.
---

# flutter-ui

1. Identify the approved source node and supported states in design/SCREEN_INVENTORY.md. Inspect the existing theme and nearby widgets before introducing a component.
2. Keep feature-specific controls local. Share repeated controls with consistent semantics. Format money from exact values and keep mutation and settlement logic outside build methods.
3. Exercise loading, empty, error and populated states where applicable. Check large text, keyboard visibility and narrow widths. Run flutter analyze and flutter test in frontend/.
