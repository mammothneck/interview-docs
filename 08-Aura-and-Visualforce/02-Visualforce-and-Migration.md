# 02 - Visualforce and Migration to Lightning

Visualforce remains relevant in legacy orgs, managed packages, and specialized PDF or page flows. Explain its lifecycle and limits, then describe a migration based on user value rather than rewriting every page automatically.

## Table of Contents

1. [Controller choices](#1-controller-choices)
2. [View state and postbacks](#2-view-state-and-postbacks)
3. [Visualforce PDF generation](#3-visualforce-pdf-generation)
4. [Plan a Visualforce-to-LWC migration](#4-plan-a-visualforce-to-lwc-migration)
5. [Choose what should remain](#5-choose-what-should-remain)

## 1. Controller choices

### Question
When would you use a standard controller, a standard controller extension, or a custom controller?

### Answer
- A **standard controller** provides the standard record behavior and actions for one object.
- A **standard controller extension** augments that behavior while retaining the standard controller context.
- A **custom controller** owns the page's data access and behavior when the standard controller is not a good fit.
- Keep controller logic testable and bulk-aware. Enforce sharing and CRUD/FLS requirements deliberately; page visibility is not a substitute for authorization.

## 2. View state and postbacks

### Question
What is view state, and how do you troubleshoot a page that exceeds its view-state limit or feels slow?

### Answer
Visualforce uses view state to preserve controller and component state across postbacks. Reduce it by keeping only necessary state, avoiding storing large collections or non-transient data unnecessarily, using pagination, and marking recomputable non-serializable state `transient` where appropriate. Profile server work and payload size separately; reducing view state does not automatically fix a slow query or expensive controller action.

## 3. Visualforce PDF generation

### Question
What tradeoffs matter when generating a PDF with Visualforce?

### Answer
- Use a Visualforce page with PDF rendering when the document layout and supported rendering behavior fit the requirement.
- Test representative fonts, page breaks, tables, images, and long or localized content; PDF rendering does not behave exactly like a browser.
- Keep data preparation in a controller or service and enforce access before rendering.
- Consider asynchronous generation and file storage for large or frequently generated documents.
- Compare alternatives when requirements include complex templates, accessible HTML, or high-volume document generation.

## 4. Plan a Visualforce-to-LWC migration

### Scenario
A business-critical Visualforce page is difficult to maintain, but it includes a custom controller, several integrations, and a printable output.

### Answer outline
- Map user journeys, dependencies, permissions, usage, and operational risks before selecting a replacement.
- Separate reusable business logic from page-specific controller code and write characterization tests around current behavior.
- Migrate interactive record workflows to Lightning pages and LWCs where they improve usability; retain a Visualforce page temporarily for unsupported or specialized output if needed.
- Replace controller endpoints with appropriately secured Apex or UI API access and review sharing, CRUD, and FLS behavior.
- Release incrementally behind a permission or navigation change, measure adoption and errors, and keep a rollback path until parity is proven.

## 5. Choose what should remain

### Question
Should every Visualforce page be rewritten?

### Answer
No. Prioritize pages with high usage, security or maintenance risk, and clear user benefit. A stable low-use page may be less risky to retain than to rewrite. The decision should account for supported features, accessibility, mobile behavior, PDF needs, integration dependencies, and the cost of maintaining both implementations during transition.
