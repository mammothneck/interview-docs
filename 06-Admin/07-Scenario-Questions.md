# 07 – Scenario Questions

> Audience: Salesforce Developer (~2.3 yrs) targeting 3+ yr roles. Each scenario: clarify -> options -> recommendation -> risks/testing. Interviewers grade your *structure* and trade-offs more than the exact tool. Tags: **[Basic]** **[Intermediate]** **[Advanced]**.

---

## Table of Contents

1. [Access & Security](#1-access--security) – Q1–Q5
2. [Automation Choices](#2-automation-choices) – Q6–Q11
3. [Data Model Design](#3-data-model-design) – Q12–Q15
4. [Data Quality & Migration](#4-data-quality--migration) – Q16–Q20
5. [Deployment & Production](#5-deployment--production) – Q21–Q25

---

## 1. Access & Security

### Q1. A user says they can't see a record. How do you troubleshoot? [Basic]
1. Confirm the exact record, user, and what "can't see" means (not in list view? error? missing field?).
2. **Object access**: profile/permission sets grant Read on the object?
3. **Record access**: OWD; role hierarchy; sharing rules; manual share, teams, territories; "Grant Access Using Hierarchies"; **Restriction rules** or scoping rules.
4. Use **Sharing** button on the record ("Why can this user see it?") and **Login As** (if allowed) to reproduce.
5. **Field access**: FLS and page layout/Dynamic Forms may hide a field.
6. **Not a security issue?** List view filters, record type visibility, search indexing delay, a record deleted/merged, or a Lightning page visibility rule.
7. Fix with the narrowest mechanism (sharing rule, permission set, team) and re-test as the user.
**Do not** widen OWD or give View All as a shortcut.

### Q2. A support team needs access to some Accounts owned by another group, but defaults are Private. [Intermediate]
Criteria-based sharing rule (e.g. Account Type = Customer, Region = EMEA) sharing to the Support public group/role with Read-only; or Account Teams if access is per-account. Check Apex/Flow run mode so automation doesn't bypass intent. Test with a user who should remain denied. (Merged from stub: identify the exact missing access first.)

### Q3. A user can see a record but not a specific field. [Basic]
FLS in profile/permission set (field-level), required layout assignment, Dynamic Forms visibility, encrypted field masking, or the field is formula referencing a hidden field. Fix via permission set, not profile hack.

### Q4. A manager should see subordinates' records but not peers'. [Basic]
Role hierarchy with "Grant Access Using Hierarchies" enabled gives upward access; peers are on separate role branches. Check role placement. For custom objects, hierarchy grants may be disabled.

### Q5. Sales reps must not see a sensitive field in reports and API. [Intermediate]
FLS hides it from UI, reports, and API (for users, not for system mode Apex). Remove Read in all permission sets/profiles; use permission set groups; for stronger needs use Shield Platform Encryption or masking. Test via the API as that user. Apex `without sharing`/system mode may still read it, so review code.

---

## 2. Automation Choices

### Q6. Flow vs Apex trigger: how do you choose? [Intermediate]
A record update must validate rules, update related records, notify another system, with growing volume.
- Clarify transaction, volume, ordering, error handling, and user feedback.
- Flow (before-save/after-save) for most declarative logic that admins maintain; Apex for complex reusable logic, heavy bulk processing, or code needing unit-test rigour.
- One owner per responsibility; avoid duplicating decision logic in Flow and trigger on the same object (or use a trigger framework plus a single flow per object).
- Callouts in async pattern (Queueable, Platform Event, Flow async path).
- Bulk test, fault paths, monitoring after deployment.

### Q7. Records are updated twice and values are inconsistent. [Advanced]
Reproduce with one record and read the debug log in order of execution: before-save flows, before triggers, validation, after triggers, after-save flows, workflow field updates (re-fires triggers), rollups. Look for recursion/re-entry after DML, competing assignments, leftover workflow rules, managed-package automation. Fix: consolidate ownership, compare old vs new to skip no-op work, static guard for triggers, and add bulk and regression tests for insert/update/re-entry.

### Q8. Design an approval process for expenses over 1,000. [Intermediate]
Entry criteria Amount > 1000; step 1 manager (Submitter's Manager field), step 2 Finance queue for > 5,000; record lock; field updates on approve/reject; email alerts; recall allowed; delegated approvers for absence. Alternative: **Flow Orchestrator/Flow Approvals** (newer). Report on approval cycle time. Test rejection path and resubmission.

### Q9. Migrate Workflow Rules and Process Builder to Flow. [Intermediate]
**Both are retired:** Workflow Rules and Process Builder reached end of support on December 31, 2025 (you can no longer create new ones; existing may continue but unsupported; verify the current status in release notes). Plan:
1. Inventory with the **Migrate to Flow** tool (Setup) and the metadata (`sf project retrieve` Workflow, Flow definitions).
2. Prioritise by risk and by object; migrate per object, consolidating into one record-triggered flow per object/context.
3. Rebuild in Flow: field updates -> before-save; emails/tasks/related updates -> after-save; time-based actions -> scheduled paths.
4. Watch differences: workflow field updates re-fired triggers and Process Builder had its own ordering; Flow order of execution differs. Use **Flow Trigger Explorer** to order.
5. Test in a sandbox with bulk data, deactivate old automation only after validation, deploy and monitor.

### Q10. A nightly job must update 2 million records. [Advanced]
Batch Apex (scope 200 or tuned) or Bulk API; avoid Flow for that scale. Use `Database.Stateful` only when needed, chain/queue, error logging with `Database.SaveResult`, schedule off-peak, and consider disabling heavy triggers/flows with a bypass custom permission. Test with volume in a Full sandbox.

### Q11. Notify an external system when an Opportunity closes. [Intermediate]
Options: Platform Event from record-triggered flow, subscriber (middleware/MuleSoft) consumes; Outbound Message (legacy); Apex Queueable callout with Named Credential; Change Data Capture. Pick events for decoupling and retry; ensure idempotency and error handling.

---

## 3. Data Model Design

### Q12. Design a data model for event registrations. [Intermediate]
`Event__c` (Date, Capacity), `Registration__c` junction (Master-Detail to Event, lookup to Contact), unique key (external ID Event+Contact) to prevent duplicates, roll-up summary `Registered_Count__c` on Event, validation preventing over-capacity, status picklist, report type Event with Registrations. Consider sharing: Master-Detail inherits Event access.

### Q13. Many-to-many: Students and Courses. [Basic]
Junction object `Enrollment__c` with two Master-Detail (or one MD + one lookup if you need independent security), fields Grade, Status, Term. Roll-ups on parents. Mention deletion cascade and sharing inheritance.

### Q14. Lookup vs Master-Detail vs Hierarchical vs External lookup? [Basic]
Lookup: optional, independent record, own owner/sharing. MD: required parent, cascade delete, roll-ups, inherits sharing. Hierarchical: User only. External/Indirect: external data via Salesforce Connect. Choose by ownership, deletion behaviour, and roll-up need.

### Q15. Storing 50M log rows. [Advanced]
Do not store in standard custom objects forever: use **Big Objects**, archive to an external store, or Data Cloud; or retention via batch deletes/scheduled flows. Consider data storage costs and query performance (indexes, selective filters, skinny tables via Support).

---

## 4. Data Quality & Migration

### Q16. Duplicate leads are being created. [Intermediate]
Matching rule (Email exact, Name fuzzy + Company) + Duplicate rule on Lead (alert on UI, block via API as required, report); cross-object with Contact; merge existing dupes (merge up to 3 per merge; Data Loader/Apex for bulk); fix source: web-to-lead validation, upsert via External ID in integrations, standardise values. Educate users and monitor Duplicate Record Sets.

### Q17. Load 500k Accounts with Contacts from a legacy system. [Intermediate]
Plan: clean source, define External IDs on both objects, sandbox rehearsal, order of load (parents, then children), use Bulk API/Data Loader with upsert, disable/bypass automation via custom permission or setting, maintain OwnerIds and CreatedDate (needs "Set Audit Fields" permission), validate counts and spot-check, then reactivate automation. Defer sharing recalculation using "Defer Sharing Calculations".

### Q18. A field type must change on a populated field. [Intermediate]
Text -> Number can fail with non-numeric data; Picklist ↔ Text conversions have rules; Master-Detail ↔ Lookup constraints. Safe approach: create new field, migrate data with a script, repoint automation, validate dependencies (Where is this used?), then retire the old field.

### Q19. A report shows different totals than a dashboard. [Basic]
Dashboard running user vs viewer, filters on dashboard components, different report, caching/refresh time, "Running user" sharing visibility, or date filters. Compare components with the source report as the same user.

### Q20. Data Cloud or multi-org customer view. [Advanced]
Ingest from orgs/systems into Data Cloud, map to the Data Model Objects, **identity resolution** rules (match on email/phone), unify into profiles, segments and activation, and write insights back. Say what you did on your project: [your specific tasks, data volumes, identity rules, challenges]. Trade-off: single org vs unified layer across multiple orgs.

---

## 5. Deployment & Production

### Q21. Deploy a field used by Flow, Apex, reports and an integration. [Intermediate]
Inventory dependencies ("Where is this used?", code search); additive, backward-compatible changes (add new field, migrate, then remove); coordinate integration release; source control + pipeline with validated tests; data migration, permission updates; rollback/forward-fix plan; post-deploy verification of key journeys, error rates, payloads. (Merged from stub.)

### Q22. Tests pass in sandbox but fail in production deploy. [Intermediate]
`SeeAllData`, data-dependent assertions, validation rules/required fields/duplicate rules existing only in prod, different sharing, record types, time zone/date, and org-specific IDs. Fix tests to create their own data with `@TestSetup` and a data factory.

### Q23. A production bug appears right after release. [Advanced]
Triage impact, communicate, decide **rollback vs forward fix** (rollback = redeploy previous commit; data changes aren't reverted), disable the offending flow/trigger via bypass switch if available, fix, test, hotfix pipeline. Post-incident review with a prevention action. Pair with your behavioural story in file 09.

### Q24. Integration user hits API limits. [Advanced]
Check API usage (System Overview / Event Monitoring), reduce polling with Platform Events/CDC, use composite or Bulk API, cache, retry with backoff, request limit increase last. Monitor with alerts.

### Q25. Explain a difficult production incident (structured). [Intermediate]
Use STAR with: Situation (impact, scale, detection), Task (your role, goal), Action (narrowing cause, communication, safe mitigation, stakeholders), Result (recovery time, prevention work), Reflection (what you'd change, test/alert added). Keep customer data out and separate your contribution from the team's. See file 09 for a tailored version. (Merged from stub.)

---

## Quick Revision
- Access issues: object -> record -> field, narrowest fix, test as user.
- Workflow Rules and Process Builder are retired: migrate to Flow.
- One owner per automation; read the order of execution.
- Use junction objects for many-to-many; external IDs for loads.
- Prefer additive changes and forward fixes.
