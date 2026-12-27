---
name: stitch-to-flutter
description: Translate an approved Kharcha Stitch screen into a reusable Flutter layout.
---

# stitch-to-flutter

1. Match project and screen ID against design/SCREEN_INVENTORY.md. Confirm developer selection, then inspect the screen read-only. Record visible regions, assets and supported states.
2. Implement the hierarchy with Flutter layout constraints and existing widgets. Distinguish the desktop landing page from mobile app content. Record missing style decisions for review.
3. Compare a rendered screen at the reference dimensions, then check text scaling, overflow and semantics. Update design evidence when an approved source changes.
