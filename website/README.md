# Kharcha landing preview

Open index.html locally. The page uses bundled fonts, symbols and CSS. It has no deployment or APK download target. The availability dialog is intentional. The desktop and mobile sources and screenshots are listed in the [Phase 9 report](../docs/PHASE_9.md).

To rebuild site.css with Tailwind CSS 3.4.19 from this directory, run `npx tailwindcss@3.4.19 -c tailwind.config.cjs -i input.css --content index.html -o site.css --minify`. Edit input.css and the config for shared styles. Retain the license files under fonts.
