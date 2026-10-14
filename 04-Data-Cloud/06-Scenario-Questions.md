# 06 — Scenario Questions

> **Difficulty tags:** 🟢 [Basic] · 🟡 [Intermediate] · 🔴 [Advanced]
> **Accuracy note:** Product behavior, UI labels and limits are release-dependent. Items marked **(verify in current docs)** should be checked before an interview. Data Cloud is now branded **Data 360** (2025); API names still use `cdp`, `ssot`, `a360`.
> **How to use:** Part 1 is generic scenarios (answer with your approach). Part 2 is your own project. Fill every `[placeholder]` with facts only you know, and don't claim numbers you can't defend.

## Table of Contents

- [Part 1 — General Scenario Questions](#part-1--general-scenario-questions) (Q1–Q20)
- [Part 2 — Your Multi-Org Project — Deep-Dive](#your-multi-org-project--deep-dive) (Q21–Q32)

---

## Part 1 — General Scenario Questions

### Q1. Two systems hold overlapping people with inconsistent emails. How do you unify them? 🟡 [Intermediate]

**Answer:**
- Ingest each source into its own DLO, keeping the source record ID and a source-system identifier.
- Map to the Party Identification, Contact Point Email and Individual DMOs with consistent normalization.
- Choose match rules from data quality and business risk. Email alone is neither unique nor permanent; combine it with name or a stable ID.
- Review matched and unmatched samples with business owners before activating.
- Keep lineage so a unified attribute can be traced to its sources.

---

### Q2. Records are in the source but missing from the unified profiles. How do you investigate? 🟡 [Intermediate]

**Answer:**
Trace the pipeline in order: connection and data stream status, ingestion results, DLO rows, DMO mapping, identity resolution job, then the unified profile query.
- Check rejected rows, null keys, normalization differences, and whether you are querying the right data space.
- Separate ingestion delay from mapping errors from match-rule behavior, using a small known record set.
- Confirm job completion and freshness timestamps before touching match rules.
- Avoid repeated full reloads as a first step.

---

### Q3. Marketing wants an audience of active learners who consented to email and have not enrolled in a course. How do you build it? 🟡 [Intermediate]

**Answer:**
Confirm the authoritative consent source and model purpose, channel and status explicitly. Build the segment from unified/related DMOs, define the exclusion with the business, and validate counts against the source (including null and revoked consent, duplicates). Send only the fields the destination needs. Test what happens when consent changes after activation.

---

### Q4. Two orgs contribute the same-named object and IDs can collide. What do you do? 🟡 [Intermediate]

**Answer:**
Never treat a Salesforce ID as globally unique across orgs. Carry a stable source-org key with every ID (for example `ORG_A:003xx...` or a composite key). Document which org owns each field and set precedence rules for conflicts. Test records that arrive in different orders. For write-back, route to the owning org and verify using both the org identity and the source ID.

---

### Q5. How do you roll out a new transform and segment safely? 🟡 [Intermediate]

**Answer:**
Deploy through the supported route (Data Kit/package) after validating dependencies in a sandbox. Run on representative data and compare row counts, null rates, duplicates and sample values against a baseline. Stage activation to a test destination or small audience. Define rollback steps, owners and freshness alerts.

---

### Q6. A batch data transform started failing after a schema change at the source. What do you do? 🟡 [Intermediate]

**Answer:**
Read the run error first (usually a missing or retyped field). Check whether the DLO schema changed or the stream mapping broke. Fix the stream or mapping, then update the transform. Re-run for the failed window only, and confirm downstream DMO counts. Prevent recurrence with a schema-change communication process and a row-count alert.

---

### Q7. Segment counts differ from what the business sees in the source. Why? 🟡 [Intermediate]

**Answer:**
Likely causes: identity resolution merged people (count by unified individual, not by source rows); a stale refresh; data space or filter differences; consent or null handling; and time zone or date boundaries. Reproduce with 5 known people and trace each through the pipeline.

---

### Q8. How would you model a one-to-many relationship such as Student to Enrolment? 🟢 [Basic]

**Answer:**
The child DMO holds a field that maps to the parent's key (for example Enrolment.StudentId to Student.Id), and you define a **relationship** between the two DMOs in the data model. Keep the same key type and format on both sides, and a source prefix if needed. Validate by joining in Data Explorer or SQL and counting orphans.

---

### Q9. Late-arriving data: an event arrives days after it happened. How do you handle it? 🔴 [Advanced]

**Answer:**
Use the **event time** field (when it happened) instead of the arrival time for engagement data. Ensure CIs and segments use the event time. Make ingestion idempotent (upsert on a stable key) so replays don't duplicate. Decide how far back incremental processing looks, since a rolling window may miss very late rows **(verify in current docs)**.

---

### Q10. A calculated insight is too slow or too expensive. What do you do? 🔴 [Advanced]

**Answer:**
Filter early, select only needed columns, avoid joining large unfiltered tables, and reduce dimension cardinality. Decide whether a streaming insight or a batch transform better fits the freshness need. Monitor credit consumption per run and schedule less often if the business tolerates it.

---

### Q11. A segment should publish to Marketing Cloud but a customer who opted out received an email. What went wrong? 🔴 [Advanced]

**Answer:**
Check the sequence: consent data freshness, whether the exclusion rule used the right consent record, the segment publish time versus the opt-out time, and any downstream list not refreshed. Fix with a suppression check at the destination, shorter refresh, and a "send-time" consent check. Treat it as a compliance incident: document, notify, remediate.

---

### Q12. How do you deal with duplicates when the source can't provide a unique key? 🟡 [Intermediate]

**Answer:**
Build a **composite key** in a transform (for example hash of normalized email + date of birth + source) and use it as the primary key. Document its limits (name changes break it). Treat identity resolution as the dedupe layer for people, and don't over-merge.

---

### Q13. Data is ingested but a Data Cloud-triggered flow never fires. 🟡 [Intermediate]

**Answer:**
Check that the flow is active, the object and data space match, and the entry condition is actually met by the arriving record. Verify the record was created or updated in the DMO (not only the DLO), and that the mapping populated the fields the condition uses. Look at the flow error emails and run a debug with a known record.

---

### Q14. How do you handle PII in Data Cloud? 🟡 [Intermediate]

**Answer:**
Minimize what you ingest, classify sensitive fields, use data spaces and permission sets to limit who sees what, don't activate more fields than needed, honor consent and deletion requests (and propagate deletes from the source), and audit access **(verify the current privacy and Shield support)**.

---

### Q15. A stakeholder asks "why not just put all this in a CRM report?" 🟢 [Basic]

**Answer:**
Data Cloud makes sense when you need data from multiple systems, large event volumes, identity resolution across sources, or near-real-time actions. If everything is in one org with modest volume, a CRM report, rollup, or flow is simpler and cheaper. Show that you can say "no" to Data Cloud.

---

### Q16. Data Action vs triggered flow vs platform event: how do you decide? 🟡 [Intermediate]

**Answer:**
Use a **triggered flow** for in-org low-code reactions; a **Data Action to Platform Event** when you want decoupled subscribers (flows, Apex); a **webhook** for external systems. Consider ordering and delivery guarantees (not strict) and volume.

---

### Q17. How would you backfill 50 million historical rows? 🔴 [Advanced]

**Answer:**
Bulk ingestion (or a connector's initial load) in controlled batches during off-hours, with the downstream flows and activations paused or filtered so you don't trigger them for history. Check credit cost first, validate samples, then switch on streaming/incremental. **(verify the file and job limits)**

---

### Q18. How do you validate that a migration into Data Cloud is complete? 🟡 [Intermediate]

**Answer:**
Compare row counts per object, distinct keys, null rates and checksums on key fields between source and DLO, then DLO and DMO. Spot-check relationships by counting orphan children. Reconcile through SQL in the Query Workspace and sign off with the business.

---

### Q19. A source system sends the same record twice with different values. Which wins? 🟡 [Intermediate]

**Answer:**
Upsert on the primary key means the last processed row wins, and arrival order isn't guaranteed. Include a last-modified timestamp, and in a transform keep the latest per key (window function with ordering). For cross-source conflicts use field-level reconciliation rules in identity resolution.

---

### Q20. What would you explain to a non-technical stakeholder about the timing of Data Cloud? 🟢 [Basic]

**Answer:**
It isn't instant: data refreshes on schedules or streams, then processing, mapping, identity resolution and segments each take time. So "real time" really means minutes for streaming paths and hours for batch ones. Agree the freshness SLA per use case **(verify current refresh options)**.

---

## Your Multi-Org Project — Deep-Dive

> Your project: **2 Salesforce orgs, 15+ objects, 10+ pipelines** using Data Streams → DLO → DMO, Data Transforms, Data Actions and Data Cloud-triggered Flows, preserving parent-child and lookup relationships on **Education Cloud**. Replace each `[placeholder]` with your actual facts.

### Q21. Give me the 60-second overview of your project. 🟢 [Basic]

**Answer:**
"We had [number] Salesforce orgs on Education Cloud, [Org A role, e.g. admissions] and [Org B role, e.g. student services], that needed to share [objects] without duplicating logic in both. I built a [hub-and-spoke / bidirectional] integration using Data Cloud: a Data Stream from each org ingests its objects into DLOs, I mapped them to DMOs, used Data Transforms to [shape/clean/merge], and Data Actions plus Data Cloud-triggered Flows to push changes to the other org. I owned [your part]. The result was [measurable outcome, e.g. sync latency of X minutes, Y objects, Z pipelines]."

---

### Q22. Why Data Cloud and not Salesforce Connect, Salesforce-to-Salesforce, or MuleSoft? 🔴 [Advanced]

**Answer:**
- **Salesforce Connect (external objects):** live read, no stored copy, so no history, no transforms, and each page view calls the other org; poor for reporting and relationships across many records.
- **Salesforce-to-Salesforce (legacy):** limited objects, no transformation, minimal error handling, effectively legacy and not for new builds **(verify current status)**.
- **MuleSoft:** the right tool for complex orchestration and many non-Salesforce systems, but it adds a separate platform, licence, and team skills.
- **Data Cloud:** we already had [the licence / a unification need], it stores the data (history and analytics), has built-in transforms, identity resolution and event actions, and avoided another platform.
- Honest trade-offs: [credit cost, latency of minutes rather than seconds, and no full transactional guarantee]. "Our deciding factor was [fill in]."

---

### Q23. How did you preserve parent-child and lookup relationships across orgs? 🔴 [Advanced]

**Answer:**
- Salesforce IDs differ per org, so I never used them as cross-org keys. Each record carried an **External ID** [field name, e.g. `Source_Key__c`] such as `[ORGPREFIX]-[SourceId]`.
- In the DLOs the key and the parent key (the foreign key) were ingested as separate fields; in the DMOs I defined relationships on those key fields, so joins worked in both directions.
- The write side used **upsert on the External ID**, and the parent lookup was set with the parent's External ID reference (relationship syntax) instead of a hard-coded ID.
- **Source prefixes** (for example `A-` and `B-`) prevented collisions of identical keys from two orgs.
- Validation: orphan-count queries per relationship ([which ones]).

---

### Q24. What if a child record arrives before its parent? 🔴 [Advanced]

**Answer:**
Arrival order isn't guaranteed across pipelines. My approach: [choose and describe]
1. **Retry/park:** the flow checks whether the parent exists by External ID; if not, it writes the child to a pending/error object [name] and a scheduled flow retries.
2. **Dependency ordering:** parent pipelines run on earlier schedules than child ones.
3. **Idempotent upsert:** when the parent lands, a reprocess of the child resolves the lookup.
4. Alternative: create a placeholder parent by External ID and fill it later (I [did / did not] do this because [reason]).
Be ready for the follow-up "how do you know it eventually resolved?" Answer: a daily orphan report.

---

### Q25. How did you handle deletes? 🔴 [Advanced]

**Answer:**
Delete events are the weakest part of most sync designs. We [chose one]:
- **Soft delete flag:** the source sets `Is_Deleted__c`/status, which is an update that triggers the flow; the target then deletes or deactivates the record. This is reliable because an update reliably fires actions.
- **Delete via ingestion/CRM stream behavior:** deleted CRM rows are removed from the DLO only per connector behavior **(verify in current docs)**, so we didn't rely on it.
- **Reconciliation:** a scheduled comparison of keys flags records present in the target but absent in the source.
Child records: [cascade or orphan policy].

---

### Q26. How did you prevent infinite loops in a bidirectional sync? 🔴 [Advanced]

**Answer:**
- An **origin field** (`Last_Synced_From__c`) set to the sending org; the flow's entry condition skips records whose origin equals the destination.
- A **"changed by integration user"** check, so integration writes don't re-trigger.
- Compare a **hash or timestamp** and only write if the value truly changed.
- Field-level ownership: each field is mastered in one org ([which]).
- Monitoring: a rate alert if one record syncs more than [N] times an hour.

---

### Q27. What latency did you get, and where does it come from? 🟡 [Intermediate]

**Answer:**
End to end about [X minutes]. Components: source change to stream refresh ([connector schedule, e.g. 15 min or as per release **verify**]), DLO to DMO processing, transform run time, trigger evaluation, and the flow or platform event hop. Latency was acceptable because [use case, e.g. enrolment status isn't second-critical]. For anything urgent I'd use [platform event / direct API] instead.

---

### Q28. What happens on failures, and how do you retry? 🔴 [Advanced]

**Answer:**
- **Ingestion failures:** visible in data stream refresh history; fix cause and re-run the refresh. Upsert makes replays safe.
- **Flow failures:** fault paths write to `[Integration_Error__c]` with record key, payload and message; a scheduled flow retries up to [N] times, then alerts [team/channel].
- **Target-side failures (validation rules, locked rows):** categorized into retryable and non-retryable.
- No silent failures was the rule: every failure is queryable.

---

### Q29. How did you secure the integration? 🟡 [Intermediate]

**Answer:**
- A dedicated **integration user** per org with a least-privilege permission set, not an admin.
- Connections use [Connected App/OAuth] credentials stored as [Named Credential/Auth Provider], not in code.
- Data Cloud permission sets per role; [data spaces] to limit exposure.
- Field-level security reviewed; student PII ([which fields]) minimized, and only mapped fields are sent.
- Webhook calls, if used, signed.
- Education data regulations: [FERPA/GDPR as applicable] reviewed with [compliance].

---

### Q30. What did it cost in credits, and how did you manage it? 🟡 [Intermediate]

**Answer:**
Credit consumption is per activity (ingestion, transforms, queries, flows/actions, etc.). I managed it by: incremental rather than full refreshes, filtering rows and columns at the stream, running transforms only as often as needed ([schedule]), and watching the usage dashboard. Our approximate usage was [figure, or "I'd have to check"]. **Never quote a rate you can't back up.**

---

### Q31. How do you monitor the pipelines in production? 🟡 [Intermediate]

**Answer:**
Stream refresh status and row counts, transform run history, flow error emails and the error object, a daily reconciliation count per object pair (source vs target), orphan counts, and credit usage. Alerts go to [channel]. A runbook describes the first three checks for each pipeline.

---

### Q32. What would you do differently? 🔴 [Advanced]

**Answer:**
Choose 3 honest items, for example:
1. Define the **External ID and key strategy** in the first sprint, not after the first collisions.
2. Build the **error/retry framework** before the first pipeline.
3. Use **Data Kits** from day one for sandbox-to-prod promotion.
4. Add **row-count reconciliation** automatically.
5. [Your own lesson, e.g. avoiding too many small pipelines, naming conventions, or testing with realistic volume.]
Also mention what worked well: [your win].
