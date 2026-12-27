---
name: figma-navigation
description: Extract verified frame transitions and navigation decisions from a Kharcha Figma prototype.
---

# figma-navigation

1. Obtain the relevant Figma file and frame IDs. Read the frame and prototype interactions through MCP. Record source, trigger, target, presentation and evidence in design/NAVIGATION.md.
2. Keep overlays distinct from routes. Record unresolved back behavior and auth guards as open questions. Screen names or canvas proximity cannot establish a transition.
3. Resolve both ends of each reported edge against the source. Walk the approved flow and compare back behavior before changing the Flutter router.
