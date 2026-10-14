# 08 – Rapid-Fire Q&A (100)

> Short answers for last-day revision. Items flagged "(verify)" are release- or edition-dependent.

## Table of Contents
1. [Data Model & Objects](#data-model--objects) – Q1–Q15
2. [Security & Sharing](#security--sharing) – Q16–Q30
3. [Flows & Automation](#flows--automation) – Q31–Q45
4. [Reports & Data Management](#reports--data-management) – Q46–Q58
5. [Deployment & DevOps](#deployment--devops) – Q59–Q75
6. [Clouds & Platform](#clouds--platform) – Q76–Q90
7. [Misc & Governor Limits](#misc--governor-limits) – Q91–Q100

## Data Model & Objects
### Q1. Standard vs custom object?
Standard ships with Salesforce (Account, Contact); custom is created by you with the `__c` suffix.
### Q2. Max Master-Detail relationships per object?
Two; at most 40 total relationships allowed (verify).
### Q3. Can you convert Lookup to Master-Detail?
Yes if every record has a parent value; MD to Lookup is blocked if roll-up summary fields exist.
### Q4. What does a Roll-Up Summary do?
Aggregates (COUNT, SUM, MIN, MAX) child values on a Master-Detail parent. Lookup rollups need Flow/Apex/DLRS.
### Q5. What is a junction object?
Object with two Master-Detail relationships, implementing many-to-many.
### Q6. Formula vs roll-up?
Formula computes from the same/parent record at read time; roll-up aggregates children and is stored.
### Q7. Record Types purpose?
Different business processes, picklist values, and page layouts per record type on one object.
### Q8. What is an External ID?
Indexed field (often unique) used for upsert and integration matching.
### Q9. What is a Big Object?
Storage for massive datasets (billions of rows) with indexed-only queries; used for archive.
### Q10. Person Accounts?
Combine Account and Contact for B2C; once enabled, cannot be disabled.
### Q11. Schema Builder?
Visual tool to view and create objects/fields.
### Q12. Can formula fields be indexed?
Not directly; ask Support for a custom index or use a stored field (verify).
### Q13. Max picklist characteristics?
Restricted vs unrestricted values; global value sets share values across objects.
### Q14. What's a polymorphic field?
Lookup that can point to multiple objects (e.g. WhatId, OwnerId).
### Q15. Auto-number field?
System-generated sequential text with a format like `INV-{0000}`.

## Security & Sharing
### Q16. Order of access evaluation?
Org login -> object (CRUD) -> field (FLS) -> record (sharing).
### Q17. OWD?
Baseline record access: Private, Public Read Only, Public Read/Write, Controlled by Parent.
### Q18. Can sharing rules restrict access?
No, they only open access. Restriction rules can restrict.
### Q19. Profile vs permission set?
Profile = one per user baseline; permission sets add access. Direction is toward minimal profiles and permission sets/groups.
### Q20. Permission Set Group?
Bundle of permission sets assigned together; can mute permissions.
### Q21. Role hierarchy vs profile?
Role controls record visibility upward; profile controls object/field/system permissions.
### Q22. View All / Modify All?
Object-level overrides of sharing; View All Data/Modify All Data are org-wide.
### Q23. Manual sharing?
Owner or authorised user shares a record; lost on owner change.
### Q24. Apex managed sharing?
Programmatic shares via `__Share` with custom Apex sharing reason.
### Q25. `with sharing` vs `without sharing`?
Enforces user's record-level sharing vs ignores it. `inherited sharing` uses caller's mode.
### Q26. Does `with sharing` enforce FLS/CRUD?
No; use `WITH USER_MODE` or `stripInaccessible`.
### Q27. Guest user restriction?
Locked down by default; use guest sharing rules and minimal permissions.
### Q28. MFA?
Required for Salesforce UI logins (contractual); use authenticator, security key.
### Q29. Login IP Ranges vs Trusted IP?
Login ranges enforce on profile; trusted IP skips verification challenge.
### Q30. What is Shield?
Platform Encryption, Event Monitoring, Field Audit Trail (paid add-on).

## Flows & Automation
### Q31. Flow types?
Screen, Record-Triggered, Scheduled-Triggered, Platform Event-Triggered, Autolaunched, Orchestration.
### Q32. Before-save vs after-save?
Before-save updates the same record fast without DML; after-save for related records, actions, callouts.
### Q33. Can before-save flows create records?
No.
### Q34. Fault path?
Connector on error; handle, log, and notify.
### Q35. Flow governor limit per transaction?
Shares Apex limits: 100 SOQL, 150 DML, 2,000 elements executed (verify).
### Q36. How to avoid DML in loops in Flow?
Collect into a collection, then one Update Records after the loop.
### Q37. Subflow benefit?
Reusable logic.
### Q38. Scheduled path?
After-save time-based action relative to a field/date.
### Q39. Workflow Rules and Process Builder status?
Retired (end of support 31 Dec 2025); migrate to Flow.
### Q40. Order of execution (short)?
Before flows -> before triggers -> validation -> save -> after triggers -> assignment/auto-response -> workflow -> after flows -> rollups -> commit.
### Q41. Flow Trigger Explorer?
Setup tool showing/ordering record-triggered flows per object.
### Q42. Flow vs Apex pick?
Flow for standard declarative logic; Apex for complex, high-volume, reusable logic.
### Q43. Invocable action?
Apex `@InvocableMethod` callable from Flow.
### Q44. Debug a flow?
Debug button, Run with rollback, flow interviews paused, Setup -> Paused Flow Interviews, debug logs.
### Q45. Approval process vs Flow Approvals?
Classic approvals are stable; Flow Approvals/Orchestrator are the newer direction (verify).

## Reports & Data Management
### Q46. Report types?
Tabular, Summary, Matrix, Joined.
### Q47. Custom report type?
Defines objects and join (with/without) for reporting.
### Q48. Bucket field?
Group values without a formula.
### Q49. Cross filter?
Filter by related object existence (with/without).
### Q50. Dashboard running user?
User whose access the dashboard shows; dynamic dashboards run as viewer.
### Q51. Data Loader vs Import Wizard?
Wizard: simple, up to 50k, UI; Data Loader: up to ~5M records, all objects, delete/export.
### Q52. Bulk API purpose?
Asynchronous large loads (Bulk API 2.0 recommended).
### Q53. Upsert?
Insert or update by Id/External ID.
### Q54. Recycle Bin retention?
15 days (verify).
### Q55. Data export?
Weekly/monthly full export via Setup.
### Q56. Duplicate management parts?
Matching rule + Duplicate rule.
### Q57. Field History Tracking limit?
20 fields per object; retained 18 months in UI, 24 months via API (verify).
### Q58. Validation rule vs required field?
Validation rule is conditional; required (field/layout) is not.

## Deployment & DevOps
### Q59. Sandbox types?
Developer, Developer Pro, Partial, Full.
### Q60. Refresh intervals?
Dev/Dev Pro 1 day, Partial 5 days, Full 29 days.
### Q61. Change set limitation?
No version control, no delete, connected orgs only, manual.
### Q62. Scratch org?
Disposable source-driven org defined by a config file (1-30 days).
### Q63. sf command to deploy?
`sf project deploy start`.
### Q64. Validate-only deploy?
`sf project deploy validate`; basis for Quick Deploy.
### Q65. Quick Deploy window?
10 days after successful validation (verify).
### Q66. Apex coverage required?
75% overall for production; triggers need >0%.
### Q67. Test level for prod?
`RunLocalTests` default with Apex.
### Q68. Destructive changes file?
`destructiveChanges.xml`, pre or post.
### Q69. `.forceignore`?
Excludes files from source tracking/deploy.
### Q70. Unlocked vs 2GP managed package?
Unlocked: customer-owned, modifiable; managed: ISV, protected IP, namespace.
### Q71. DevOps Center?
Git-backed pipeline UI for work items and promotion.
### Q72. Delta deployment?
Deploy only changed files (e.g. sfdx-git-delta).
### Q73. JWT flow in CI?
Connected App with certificate; signed JWT exchanges for a token.
### Q74. Environment-specific config?
Named Credentials, Custom Metadata, custom settings.
### Q75. Rollback strategy?
Redeploy previous commit or forward fix; data changes are not auto-rolled back.

## Clouds & Platform
### Q76. Lead conversion creates?
Account, Contact, optional Opportunity.
### Q77. Standard Price Book?
Required; every product starts there.
### Q78. Forecast categories?
Pipeline, Best Case, Commit, Closed, Omitted.
### Q79. Omni-Channel needs?
Service channel, routing config, queue, presence status, agent capacity.
### Q80. Entitlement vs Milestone?
Entitlement = support level; milestone = timed step in its process.
### Q81. Knowledge object?
`Knowledge__kav`.
### Q82. Experience Cloud templates?
LWR (modern) and Aura.
### Q83. High-volume portal sharing?
Sharing sets and share groups.
### Q84. Hyperforce?
Salesforce running on public cloud infrastructure.
### Q85. Multi-tenancy?
Shared infrastructure, isolated data, governor limits.
### Q86. Metadata-driven?
Customisations stored as metadata, interpreted at runtime.
### Q87. Releases per year?
Three: Spring, Summer, Winter.
### Q88. Education Cloud model?
EDA historically on Account model; newer model evolving (verify).
### Q89. Messaging session object?
`MessagingSession`.
### Q90. Agentforce?
Salesforce's AI agent platform: topics, actions, instructions, Atlas reasoning, Einstein Trust Layer.

## Misc & Governor Limits
### Q91. SOQL queries per sync transaction?
100 (200 async).
### Q92. DML statements?
150.
### Q93. Records returned by SOQL?
50,000.
### Q94. Heap size?
6 MB sync, 12 MB async.
### Q95. CPU time?
10 s sync, 60 s async.
### Q96. Callouts?
100 per transaction, 120 s total timeout.
### Q97. Batch size?
Default 200; max 2,000.
### Q98. Future vs Queueable?
Queueable supports objects, chaining, and Job Id; preferred.
### Q99. Platform Event vs CDC?
Platform event: custom message; CDC: record change stream.
### Q100. Debug log levels?
NONE, ERROR, WARN, INFO, DEBUG, FINE, FINER, FINEST.
