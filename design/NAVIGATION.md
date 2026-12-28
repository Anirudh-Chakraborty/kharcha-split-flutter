# Navigation evidence

The Flutter client launches authentication. The approved [Stitch project](https://stitch.google.com/projects/5957279063089892051) supplies visuals. Its project and screen listings expose no interaction graph.

## Observed dashboard links

On 2026-12-28 the Home — Home Dashboard HTML (`node_16437136800978934124`) contained these fragment links. The third column identifies possible matches in the [inventory](SCREEN_INVENTORY.md). The links themselves do not specify destination nodes.

| Trigger | Observed href | Candidate destination |
| --- | --- | --- |
| Home tab | `#home` | Home — Home Dashboard (`node_16437136800978934124`) |
| Groups tab and groups section link | `#groups` | Groups — Groups Overview (`node_2213348560850212346`) |
| Activity tab | `#activity` | Activity — Activity Overview (`node_12087676546187724023`) |
| Profile tab | `#profile` | Profile — Profile Overview (`node_5890033547523392864`) |
| Debt summary link | `#all-debts` | Home — Consolidated Balances (`node_12937300178377290809`) |
| Group cards | `#flat-402`, `#goa-weekend`, `#office-chai` | Groups — Group Details — Expenses (`node_9325677344112653647`) |

## Flows to confirm

These review scenarios group related designs by task. Arrows indicate proposed steps only. Dialogs are overlays. Confirm each trigger and destination with a prototype or developer before implementation.

| Task | Proposed sequence | Open decision |
| --- | --- | --- |
| Enter the app | Splash Screen → Welcome Screen → Sign In → Home Dashboard | When can returning users skip onboarding? Where do Register and Forgot & Reset Password return? |
| Create a group | Groups Overview → Create or Join Group → Group Created Confirmation (dialog) → Group Details — Expenses | Does joining bypass confirmation? How are Balances and Group Members & Settings opened? |
| Add a bill | Home Dashboard → Select Group for Add Bill → Add Shared Expense → Configure Expense Split → Add Shared Expense | Does saving open Expense Details or return to the group? When is Offline Bill Queue shown? |
| Send a payment | Settlements Overview → Individual Balance Details → Settlement Payment Options (dialog) → UPI Payment Handoff (dialog) → Mark Payment Sent (dialog) | Return never confirms payment. |
| Review a payment | Pending payment → Confirm Payment Receipt (dialog) or Reject Settlement | Which screen opens the pending payment for the recipient? |

Activity and Profile have dashboard links. Widget taps and website entry points remain unspecified. For each transition, record the source and target IDs, trigger, presentation, back or dismissal behavior, authentication requirements and evidence. Confirm deep links and inaccessible group handling separately.

## Phase 1.1 implementation for review

The five 390 × 884 onboarding and authentication nodes in SCREEN_INVENTORY.md supplied the logo, dark green (#123D34) headers, 16/24 gutters, welcome benefits, account forms and two recovery steps. Stitch specifies Manrope and Inter. Flutter currently uses platform typography. Email and Google are the only sign-in options. Recovery is split into two pages. Loading, errors and the minimal account shell are implementation choices.

Splash restores a session or opens Welcome. Create account and Sign in open the corresponding forms and registration leads to code and password verification, then Sign in. Sign in also offers verification and resend. Google is available on both forms. A collision opens explicit password confirmation and a second Google selection. Successful login opens the shell. These new states are proposed extensions of the three authentication nodes in Stitch project 5957279063089892051. Final typography and spacing review is pending. Forgot password opens email entry, then code and password entry, then Sign in. Back reverses recovery steps or returns from either account form to Welcome. Sign out returns to Welcome. This describes Phase 1.1. These routes and visual deviations await review.

## Phase 2

Authentication or restoration opens Home. Tabs retain state. Add Bill requires current group selection. Balances and Settle Up expose group-specific obligations. New Group leads to Groups. Activity shows pending requests. Profile displays session information and sign-out confirmation. Creation, payment actions and history remain deferred. Retry, empty states and back to Home are implementation choices for review.
