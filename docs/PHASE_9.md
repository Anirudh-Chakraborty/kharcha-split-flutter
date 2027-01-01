# Phase 9 — Kharcha V1.1 owner review

**2026-12-31 · Local implementation and comparison complete for review. Visual sign-off remains open.**

## Scope and implementation

Reviewed [V1](PRODUCT_SPECIFICATION.docx), [owner decisions](BUSINESS_RULES.md), [architecture](ARCHITECTURE.md), [contract](API_CONTRACT.md), [inventory](../design/SCREEN_INVENTORY.md) and prior evidence from [groups](phase3/report.md), [notifications](PHASE_7.md) and [offline](PHASE_8.md).

- Bundled licensed Inter and Manrope, aligned surface, type, spacing, button and card styles, revised splash and welcome, added shared summary panels and clarified group selection. Group tabs now suppress duplicate overview bars. In-tab bill editors retain a local back control.
- Added field errors and focus for invalid bill input, separate split configuration with retained draft, grouped INR display, local dates and settlement times. Balance filters leave pending reservations and totals untouched. Refined payment prompts, rejection styling, account ordering and offline notices.
- Added a widget setup page with snapshot preview, visibility notice and launcher fallback. Updated native summary colors and radius. Pinning still uses the Android host.
- Built the [responsive website](../website/index.html) with local assets, navigation, FAQ and a pre-release dialog. Examples are website illustrations. No APK is served.
- No changes to backend, API, storage schemas, authentication, allocation, settlement writes, push registration or replay protocols. Production widgets retain their repositories. Test data stays in the capture and test suites. No V2 screens, deployment, signing, commit or push.

## Visual audit

Read-only Stitch MCP project [5957279063089892051](https://stitch.google.com/projects/5957279063089892051) returned 33 designs. Inspected 28 Android entries including five dialogs and the widget setup, plus two website entries. Excluded the three personal and analytics entries. No Figma prototype link was available.

Each link below opens **Stitch HTML on the left and the implemented render on the right**. Stitch returned HTML without screenshot files. Chrome rendered those sources at inventory dimensions using local Tailwind, fonts and the project logo. Reference form controls and icon weights can differ from the Stitch canvas. Gray padding fills unequal heights. Dialog references are standalone and Flutter shows their full route context. Android renders are Flutter widget-test screenshots with synthetic transport at 390 px width, generally 884 px high, with taller home and group creation views. These exclude system chrome, soft keyboard and launcher. Website captures use full-page Chrome. This is a visual comparison, without pixel equivalence or device certification.

Shared differences include Material glyphs, navigation indicators, touch target heights, text wrapping and scrollable actions. Real content lengths, empty states and server permissions change row counts and action visibility. The table records observed differences and implementation decisions for owner review.

| Comparison | Stitch ID | Differences and rationale |
| --- | --- | --- |
| [Onboarding — Splash Screen](../design/screenshots/phase9/compare/0.png) | `node_12045789536551771721` | Brand block sits higher and the caption stays with it. Progress appears during session work so the idle screenshot has no bottom progress bar. |
| [Onboarding — Welcome Screen](../design/screenshots/phase9/compare/1.png) | `node_405952462821316849` | Feature tiles and actions follow the header with less whitespace. The scroll view keeps controls reachable on short displays. |
| [Authentication — Sign In](../design/screenshots/phase9/compare/2.png) | `node_12199804991646374897` | Email, Google and verification recovery extend the username mockup to match real authentication. Material fields and buttons are taller. |
| [Authentication — Register](../design/screenshots/phase9/compare/3.png) | `node_10159557775954362730` | Google and the real account fields change ordering and spacing. Registration leads to verification. |
| [Authentication — Forgot & Reset Password](../design/screenshots/phase9/compare/4.png) | `node_595510193591345874` | Email request and code/password entry are sequential for the API. Only the first step is shown. |
| [Home — Home Dashboard](../design/screenshots/phase9/compare/5.png) | `node_16437136800978934124` | Summary inset and navigation indicator differ. Cards omit people counts and use tappable rows for details. Shorter lists reflect the fixture. |
| [Home — Consolidated Balances](../design/screenshots/phase9/compare/6.png) | `node_12937300178377290809` | Filters omit counts and the net badge. Reminder actions stay in Activity to preserve its permission and cooldown handling. |
| [Home — Select Group for Add Bill](../design/screenshots/phase9/compare/7.png) | `node_5396710411587347303` | Persistent tab bar, direct group selection and inline creation action replace the sticky footer. Personal option excluded by V1. |
| [Groups — Groups Overview](../design/screenshots/phase9/compare/8.png) | `node_2213348560850212346` | Summary omits aggregate membership because dashboard data lacks counts. Icon shortcuts and net cards replace large buttons and member summaries. |
| [Groups — Create or Join Group](../design/screenshots/phase9/compare/9.png) | `node_15768302240246646646` | Code sharing follows creation because the server issues the code. Join supports a link and preview. No sample invitation appears before creation. |
| [Groups — Group Created Confirmation — Dialog](../design/screenshots/phase9/compare/10.png) | `node_11879377518473370973` | Scrollable Material overlay includes the real group and code. Backdrop and vertical placement reflect the host screen. |
| [Groups — Group Details — Expenses](../design/screenshots/phase9/compare/11.png) | `node_9325677344112653647` | Expenses shows dated history and an inline Add Bill action. Pairwise totals live on Balances to avoid duplicating reads. Details remains a fourth tab. |
| [Groups — Group Details — Balances](../design/screenshots/phase9/compare/12.png) | `node_13944351280924879398` | Directional cards and filters replace total spend, settled members and inline itemization. The endpoint returns outstanding debts. Tap for contributions. |
| [Groups — Group Members & Settings](../design/screenshots/phase9/compare/13.png) | `node_4009225988696317210` | Member roles, invitation controls and guarded exit follow the API. Rename, archive and removal lack approved contracts. No synthetic handles. |
| [Expenses — Add Shared Expense](../design/screenshots/phase9/compare/14.png) | `node_18101118162069197445` | Amount, free-text payment mode, notes, date and payer precede split configuration. No preset method chips. The group tab header remains visible for in-tab creation. |
| [Expenses — Configure Expense Split](../design/screenshots/phase9/compare/15.png) | `node_17485337710610387016` | Equal and Percentage only. Checkboxes and computed preview replace custom amounts. Save Bill commits directly. Scroll accommodates more members. |
| [Expenses — Expense Details](../design/screenshots/phase9/compare/16.png) | `node_11433787479843119800` | Optional metadata hides when absent. Creator actions sit below the split. The fixture contains an equal split and no notes. |
| [Settlements — Settlements Overview](../design/screenshots/phase9/compare/17.png) | `node_10170715036001077077` | Pending rows open review. Fixture has no resolved history. This route uses Back instead of a duplicate global tab bar. |
| [Settlements — Individual Balance Details](../design/screenshots/phase9/compare/18.png) | `node_16352871169181785017` | Signed entries and Settle Up replace inline app selection. Recipient UPI data is requested during payment only. |
| [Settlements — Settlement Payment Options — Dialog](../design/screenshots/phase9/compare/19.png) | `node_7699643262795060032` | Partial amount input and validation make this taller. Material actions wrap to keep tap targets usable. |
| [Settlements — UPI Payment Handoff — Dialog](../design/screenshots/phase9/compare/20.png) | `node_6569962350064236623` | QR and copy fallback are inline, requiring extra height. Opening the external app never confirms a transfer. |
| [Settlements — Mark Payment Sent — Dialog](../design/screenshots/phase9/compare/21.png) | `node_697691844364850849` | Explicit declaration and receiver reminder use the entered amount. Dialog wraps over the live route. |
| [Settlements — Confirm Payment Receipt — Dialog](../design/screenshots/phase9/compare/22.png) | `node_7320553131899343821` | Success follows a separate receipt review and server confirmation. Summary uses payer, group and amount with a compact Done action. |
| [Settlements — Reject Settlement](../design/screenshots/phase9/compare/23.png) | `node_14894979799643881429` | Reason and note scroll with the actions. Status is in a separate card and confirmation uses clay. No unsupported payment metadata. |
| [Activity — Activity Overview](../design/screenshots/phase9/compare/24.png) | `node_12087676546187724023` | Pending direction counts replace monthly aggregates. Review opens on tap. Filters, read controls and reminders reflect inbox capabilities. |
| [Profile — Profile Overview](../design/screenshots/phase9/compare/25.png) | `node_5890033547523392864` | Profile uses email, separate editors and push settings. No unsupported phone verification badge. Capture uses a fixture without account storage, so device tools are captured separately. |
| [Profile — Offline Bill Queue](../design/screenshots/phase9/compare/26.png) | `node_13880603045097829965` | Queue shows record status, bill date and available actions. No inferred network badge or queue age. Capture has one pending item. |
| [Profile — Android Home Screen Widget](../design/screenshots/phase9/compare/27.png) | `node_1998802027748491714` | Flutter setup previews cached totals with a visibility notice. One native summary remains. The detailed named-debt layout and exact 4×2 and 4×4 sizing are outstanding. Phase 8 stores totals only. |
| [Website — Landing Page — Desktop](../design/screenshots/phase9/compare/28.png) | `node_12552342309080165047` | Responsive desktop sections follow the source. V1 split copy and availability dialog replace unsupported amounts and live download instructions. Unapproved legal and support links omitted. |
| [Website — Landing Page — Mobile](../design/screenshots/phase9/compare/29.png) | `node_3043513767762667772` | Mobile uses the compact source at widths below 1024 px with a wider tablet cap. The same copy and footer changes shorten the page. |

## Checks

| Local command or check | Result |
| --- | --- |
| backend — `./mvnw test` | 19 passed, zero skipped or failed. Existing PostgreSQL coverage includes validation, authorization, rollback, competing writes and replay. |
| frontend — `flutter analyze` | No issues. |
| frontend — `flutter test -r expanded` | 20 passed. Updated the prior inline split expectation to exercise invalid amount, configuration and draft restoration. Added direction filter coverage. Existing checks include narrow layouts, 1.5× text on balances, retry, session rotation, payment retries and offline isolation. |
| frontend — `flutter test --update-goldens test/phase9_capture.dart` | Separate capture test passed and wrote 28 PNGs. Regeneration overwrites actuals. Comparison PNGs are snapshots of this review. |
| frontend — `flutter build apk --debug` | Built locally at frontend/build/app/outputs/flutter-apk/app-debug.apk. |
| Chrome | [320](../design/screenshots/phase9/320.png), [390](../design/screenshots/phase9/390.png), [768](../design/screenshots/phase9/768.png), [1024](../design/screenshots/phase9/1024.png), [1280](../design/screenshots/phase9/1280.png). No body width overflow or broken fragment targets. Mobile menu opened and closed, FAQ expanded, availability dialog opened and Escape dismissed it. |

## Defects and evidence

DEF-001 through DEF-005 lack reproduction steps. DEF-006 and DEF-007 reflect the owner’s latest testing report.

| ID | Status | Evidence |
| --- | --- | --- |
| DEF-001 | Unverified | No matching tracked description found. |
| DEF-002 | Unverified | No matching tracked description found. |
| DEF-003 | Unverified | No matching tracked description found. |
| DEF-004 | Unverified, carried forward | Phase 7, Phase 8 and prior roadmap mention deferral only. |
| DEF-005 | Unverified, carried forward | Phase 8 and prior roadmap mention deferral only. |
| DEF-006 | Locally verified | Verified after ADB reconnection. Production retesting pending. |
| DEF-007 | Open — high priority | Settlement screen lifecycle error. Scheduled for Phase 12 investigation and resolution. |

Confirmed independently from source or renders before refinement were raw ISO bill dates, a single long bill and split form, repeated overview headers and missing bundled fonts. These were addressed without assigning speculative defect IDs. The visible Expenses tab already existed. The detailed widget discrepancy remains confirmed by source comparison.

## Remaining verification and blockers

- Review the visual differences, especially widget scope, retained group navigation, account controls and pre-release website content. A named-debt launcher would expose additional financial information and needs a deliberate storage and visibility decision.
- This run did not verify physical Android rendering, native widget placement or resizing, all keyboard and accessibility combinations, live two-account flows, Google or email delivery, FCM delivery, real UPI chooser and return, or process death and network reconnection. Prior device reports are historical evidence only. Passing local tests limits regression risk to the paths exercised.
- Website release metadata, legal destinations and signed distribution remain unavailable. Phase 10 has not started.
