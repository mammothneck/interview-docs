# 02 - LWC Interview Prep (3+ Years Salesforce Developer)

Q&A-style prep notes for Lightning Web Components, aimed at moving from ~2 years of experience (metadata-driven LWCs, analytics dashboards) to 3+ year developer roles.

Each file starts with a table of contents. Concept files use `### Q<n>. Question [Basic|Intermediate|Advanced]`. The coding file uses `### Q<n>. Title — 🟢 Easy | 🟡 Medium | 🔴 Hard` with **Problem**, full code, **Explanation**, and **Follow-ups**.

## Files

| # | File | Focus |
|---|------|-------|
| 01 | [01-LWC-Fundamentals.md](01-LWC-Fundamentals.md) | Web standards, shadow/light DOM, bundle and meta file, decorators and reactivity, lifecycle hooks, template directives, slots, styling, Aura vs LWC |
| 02 | [02-Component-Communication.md](02-Component-Communication.md) | `@api` properties/methods, CustomEvents (bubbles/composed), sibling patterns, Lightning Message Service, Aura/VF interop |
| 03 | [03-Data-Access-Apex-and-LDS.md](03-Data-Access-Apex-and-LDS.md) | LDS and UI API wire adapters, record forms, wire vs imperative Apex, caching, `refreshApex`, `notifyRecordUpdateAvailable`, GraphQL |
| 04 | [04-Navigation-Toasts-Modals-Utilities.md](04-Navigation-Toasts-Modals-Utilities.md) | `NavigationMixin` page references, `CurrentPageReference`, toasts, `LightningModal`, alert/confirm, quick actions, Flow screens, resource loader |
| 05 | [05-Performance-Security-Testing.md](05-Performance-Security-Testing.md) | Performance, pagination and infinite loading, debouncing, LWS/CSP/XSS, Jest testing and mocks, debugging, accessibility |
| 06 | [06-Scenario-and-Coding-Questions.md](06-Scenario-and-Coding-Questions.md) | **Live-coding practice set:** 28 basic build-it-now problems (parent/child, events, LMS, wire/imperative Apex, datatable, forms, todo, counter, toasts, navigation) plus 3 optional advanced ones |
| 07 | [07-Rapid-Fire-QA.md](07-Rapid-Fire-QA.md) | 120 one-to-three-line Q&A across all LWC topics for last-minute revision |

## Suggested Study Order

1. **Foundation (Days 1-2):** `01-LWC-Fundamentals`, focusing on decorators, reactivity, lifecycle hooks, and `lwc:if`/`for:each`.
2. **Communication (Day 3):** `02-Component-Communication`. You must be able to draw parent → child, child → parent, and LMS flows on a whiteboard.
3. **Data (Days 4-5):** `03-Data-Access-Apex-and-LDS`. Know when to choose LDS vs wired Apex vs imperative Apex, and why `refreshApex` sometimes does nothing.
4. **Platform utilities (Day 6):** `04-Navigation-Toasts-Modals-Utilities`.
5. **Senior-level signal (Day 7):** `05-Performance-Security-Testing`. Have one Jest test and one performance fix you can explain.
6. **Live-coding practice (Days 8-10):** `06-Scenario-and-Coding-Questions`. This is the hands-on set. For each problem, write the code yourself in VS Code or a scratch org before reading the answer, time yourself (10-15 minutes for 🟢, 20-25 for 🟡), and talk through your reasoning out loud. Do Q1-Q28 first; the "Advanced (optional)" section is only for extra time.
7. **Night before / morning of:** `07-Rapid-Fire-QA`.

## How to Use

- Answer each question out loud first, then compare.
- Tie answers to your own work: your metadata-driven LWCs (see 06 A2 for the pattern) and analytics dashboards (wire adapters, datatables, caching, refresh strategy) make strong 60-90 second STAR stories.
- LWC features change with each release (for example `lwc:if`, `lwc:ref`, native shadow, `LightningModal`). Verify release-dependent details against the current LWC Developer Guide and release notes before the interview.
