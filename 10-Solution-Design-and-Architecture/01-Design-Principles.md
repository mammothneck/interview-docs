# Salesforce Design Principles (3+ Years / Design Round)

How a mid-level Salesforce developer is expected to *think* before building: when to use clicks vs code, how to design within multi-tenant limits, how Flow and Apex share one object, and how to build frameworks (triggers, config, logging) that a team can keep up over time.

> Limits quoted here are the long-standing, documented per-transaction governor limits. Salesforce releases three times a year (Spring / Summer / Winter), so anything marked **(verify)** should be checked against the current release notes before your interview.

## Table of Contents

1. [Section A – Clicks vs Code (Q1–Q4)](#section-a--clicks-vs-code)
2. [Section B – Multi-Tenancy and Governor-Limit-Aware Design (Q5–Q8)](#section-b--multi-tenancy-and-governor-limit-aware-design)
3. [Section C – Automation Strategy for One Object (Q9–Q12)](#section-c--automation-strategy-for-one-object)
4. [Section D – Trigger Architecture (Q13–Q15)](#section-d--trigger-architecture)
5. [Section E – Configuration via Custom Metadata (Q16–Q18)](#section-e--configuration-via-custom-metadata)
6. [Section F – Error Handling and Logging Architecture (Q19–Q21)](#section-f--error-handling-and-logging-architecture)
7. [Section G – Reusable Component Design (Q22–Q24)](#section-g--reusable-component-design)
8. [Section H – Naming Conventions (Q25–Q26)](#section-h--naming-conventions)
9. [Section I – Technical Debt (Q27–Q28)](#section-i--technical-debt)
10. [Section J – Documentation: ADRs and TDDs (Q29–Q31)](#section-j--documentation-adrs-and-tdds)
11. [Quick Revision Table](#quick-revision-table)

---

## Section A – Clicks vs Code

### Q1. How do you decide between a declarative (clicks) and a programmatic (code) solution? — [Intermediate]

**Short answer:** Default to the simplest tool that meets the requirement *reliably at the expected scale*, and that the team who will own it can maintain. "Clicks first" is a starting bias, not a rule.

**Decision framework (walk through it out loud):**

| Question | Leans declarative | Leans code |
|---|---|---|
| Who maintains it? | Admins / business analysts | Developers with CI/CD and tests |
| Complexity of logic | Linear rules, simple branching | Complex branching, recursion, maps, sorting, string parsing |
| Data volume per transaction | Small to moderate | Large batches, data loads, 200-record chunks with heavy logic |
| Performance sensitivity | Normal | Tight CPU budgets, many related queries |
| Reuse | One-off on one object | Shared service across objects / entry points |
| Testability | Flow tests are improving but limited | Full unit tests, mocks, asserts, coverage gates |
| Integration | Simple HTTP Callout action / External Services with a clean OpenAPI spec | Complex auth, retries, pagination, payload transformation |
| Error handling | Fault paths are fine | Need partial success, `Database.SaveResult` handling, finalizers, retries |
| Transaction control | Default | Savepoints, `FOR UPDATE`, ordering guarantees |

**Typical outcomes:**

- Field defaults, simple same-record updates → **before-save record-triggered Flow** (very fast; no extra DML).
- Notifications, simple related-record creation, guided screens → **Flow**.
- Complex validation across many related records, heavy data processing, integrations with retries, anything over large volumes → **Apex**.
- **Hybrid** is common and good: Flow orchestrates, Apex does the heavy lifting through an `@InvocableMethod`. Admins keep control of *when*, developers own *how*.

**What interviewers want to hear:** you consider *maintainability, scale, testability, and team skills*, not just "can it be done in Flow".

> **Tie to your experience:** "For the Zoho sync I used Apex because I needed retries, payload mapping and partial-failure handling. For simple field stamping on the same objects we kept before-save Flows so admins could change them."

**Follow-ups:**
- *"Isn't Flow always slower than Apex?"* — Not always. Before-save flows are designed to be very fast for same-record updates. After-save flows and complex loops can use more CPU than equivalent bulkified Apex. Measure, don't assume.
- *"What would make you move an existing Flow to Apex?"* — CPU timeouts at volume, too many elements making it unreadable, need for unit tests, recursion problems, or the same logic being needed from several entry points.

---

### Q2. What are the risks of "everything in Flow" and "everything in Apex"? — [Intermediate]

| Approach | Risks |
|---|---|
| Everything in Flow | Huge flows that are hard to diff in Git and review; logic spread across many flows on one object with unclear order; weaker unit testing; CPU timeouts on bulk loads; admins changing production logic without the release process |
| Everything in Apex | Every small business change needs a developer and a deployment; slower delivery; admins can't self-serve; over-engineering simple requirements |

**Balanced answer:** Agree an **automation strategy per object** (see Section C), keep heavy and shared logic in Apex services, expose them to Flow as invocable actions, and make configurable values live in Custom Metadata so neither approach needs hard-coding.

---

### Q3. Workflow Rules and Process Builder — what's the current position? — [Intermediate]

- Salesforce **retired Workflow Rules and Process Builder** in favour of Flow. End of support was announced for **31 December 2025** (verify exact status in your org). You can no longer create new ones, and existing ones should be migrated with the **Migrate to Flow** tool.
- In a design answer, never propose Workflow Rules or Process Builder for new work. If asked about a legacy org: "First step is an inventory of all automation per object, then migrate to Flow / Apex with an agreed order."

---

### Q4. When would you use External Services, Invocable Apex, or a custom LWC instead of a standard Flow element? — [Advanced]

| Need | Tool |
|---|---|
| Call a REST API with a clean OpenAPI spec, simple auth via Named Credential | **External Services** (generates Flow actions from the spec) |
| Business logic too complex for Flow, called from Flow | **`@InvocableMethod`** Apex (bulk-safe: takes `List<Request>`) |
| A screen component Flow doesn't have (rich table, file preview, custom picker) | **LWC as a Flow screen component** (`lightning__FlowScreen` target) |
| Logic reused by Flow, LWC, REST and batch | Apex **service class**, with thin wrappers per entry point |

**Key design point:** Invocable methods must be **bulkified** — Flow batches interviews together, so one call can contain many requests.

---

## Section B – Multi-Tenancy and Governor-Limit-Aware Design

### Q5. What does multi-tenancy mean for how you design solutions? — [Intermediate]

**Multi-tenancy:** many customer orgs share the same infrastructure (application servers, database). Your org's data is logically separated (by Org ID) but physically shares resources. Metadata-driven: your customizations are stored as metadata and interpreted at runtime.

**Design implications:**

1. **Governor limits** exist so one tenant can't starve the others. Every design must budget SOQL, DML, CPU, heap and callouts.
2. **No server control:** no long-running processes, no threads, no OS access. Long work is chunked into async jobs (Batch, Queueable) that the platform schedules — so **async start time is not guaranteed**.
3. **Shared database, query optimizer:** queries must be **selective** on large objects; the optimizer uses statistics across your data.
4. **Release cadence:** three upgrades a year happen to you; use API versions, avoid relying on undocumented behaviour, and run regression tests in preview sandboxes.
5. **Org-wide limits** (API calls per 24 hours, async Apex executions per 24 hours, data/file storage, platform event allocations) matter as much as per-transaction limits.

---

### Q6. Which governor limits drive most design decisions? — [Intermediate]

| Limit (per transaction) | Synchronous | Asynchronous |
|---|---|---|
| SOQL queries | 100 | 200 |
| Records retrieved by SOQL | 50,000 | 50,000 |
| DML statements | 150 | 150 |
| Records processed by DML | 10,000 | 10,000 |
| CPU time | 10,000 ms | 60,000 ms |
| Heap size | 6 MB | 12 MB |
| Callouts | 100 | 100 |
| Total callout timeout | 120 s | 120 s |
| `System.enqueueJob` calls | 50 | 1 (from a Queueable) |
| `@future` calls | 50 | 0 in future/batch (can't call future from future) |

Batch Apex: `start()` with a `QueryLocator` can return up to 50 million records; `execute()` scope defaults to 200, max 2,000. Up to 5 batch jobs can be active/queued at once, plus up to 100 `Holding` in the Apex Flex Queue.

**How limits shape design:**

| Limit | Design response |
|---|---|
| SOQL 100 | Query once per transaction, use maps, selector classes, cache results in static variables |
| DML 150 | Collect records in lists/maps, one DML per object type; Unit of Work pattern |
| 50,000 rows | Aggregate queries, filter selectively, move to Batch / Apex cursors **(verify cursor GA status and limits)** |
| CPU 10s | Avoid nested loops (use maps), move heavy work to async, reduce automation count per object |
| Heap 6 MB | Don't load huge blobs/JSON; query only needed fields; stream through batch |
| Callouts after DML | You can't make a callout after uncommitted DML in the same transaction → do callouts first or move them to async |

> **Tie to your experience:** "Processing 500K+ records forced me to use Batch with a selective QueryLocator, scope tuned to avoid CPU limits, and `Database.Stateful` only for small counters — not for collecting records, which would blow heap."

---

### Q7. What is "limit-aware" design beyond 'no SOQL in loops'? — [Advanced]

1. **Budget per transaction.** On a busy object, a record save may run: before-save flows, triggers, validation rules, after-save flows, roll-ups, sharing. All share one budget. Design each component to use a *small, predictable* share.
2. **Bulk by default.** Every entry point (trigger, invocable, REST, batch) must handle 200 records (a trigger chunk) without changing behaviour.
3. **Filter early.** In triggers, only process records where relevant fields changed (`oldMap` comparison). This is the biggest CPU saver.
4. **Push work async when the user doesn't need it now.** Queueable with Finalizer, Platform Event, or after-save "Run Asynchronously" path in Flow.
5. **Use `Limits` class for defensive checks** in shared frameworks (e.g. stop processing and re-enqueue if `Limits.getCpuTime()` approaches the limit).
6. **Design for org-wide limits too:** daily async executions, API requests per 24h, platform event delivery allocations.
7. **Avoid recursion** with change-detection rather than only static booleans (a static boolean breaks for >200-record DML where the trigger runs per chunk).

---

### Q8. A user's save fails with "Apex CPU time limit exceeded" on Opportunity. How do you approach it as a design problem? — [Advanced]

1. **Reproduce and measure:** debug log with `APEX_PROFILING` at FINEST, or Apex log analyzer; check which automations fire (Flow Trigger Explorer + triggers).
2. **Inventory automation on the object**: often 5+ flows, triggers, managed package triggers, roll-ups re-firing parent automation.
3. **Typical causes:** nested loops, triggers re-firing through field updates, after-save flows doing updates on the same record (causes a second save), cascades to parent records whose automation fires too.
4. **Fixes in order of impact:** entry criteria/change detection → consolidate flows → move same-record updates to before-save → move non-urgent work async → optimise loops with maps → reduce cascades.
5. **Prevent:** an agreed automation strategy and a per-object automation register (Section C).

---

## Section C – Automation Strategy for One Object

### Q9. Explain the order of execution and where Flow and Apex fit. — [Intermediate]

Simplified order of execution on save (insert/update):

```
 1. Load record / initialise new values from request
 2. System validation (UI: layout-required fields, field formats, max length)
 3. Before-save record-triggered FLOWS         <-- "fast field updates"
 4. Before TRIGGERS (Apex)
 5. System validation again + CUSTOM VALIDATION RULES
 6. Duplicate rules
 7. Record saved to database (not committed)
 8. After TRIGGERS (Apex)
 9. Assignment rules, auto-response rules
10. Workflow rules (legacy) -> field updates re-run before/after update triggers once
11. Escalation rules
12. "Flow automations": processes (legacy), flows launched by processes,
    AFTER-SAVE record-triggered FLOWS  (order between these not guaranteed,
    except as controlled by Flow Trigger Order)
13. Entitlement rules
14. Roll-up summary / cross-object workflow on parent -> parent goes through its own save
15. Criteria-based sharing evaluation
16. COMMIT
17. Post-commit: emails sent, async Apex (future/queueable) enqueued,
    "Run Asynchronously" flow paths, platform events "publish after commit"
```

**Key facts to say:**
- Before-save flows run **before** before triggers.
- Custom validation rules run **after** before triggers — so a before trigger can fix data that a validation rule would otherwise reject.
- After-save flows run **after** after triggers.
- Within the same type (multiple flows on one object and timing), use **Flow Trigger Order** (values 1–2000) and inspect with **Flow Trigger Explorer**. Multiple Apex triggers on one object have **no guaranteed order** — hence "one trigger per object".

---

### Q10. Design an automation strategy for a busy object like Opportunity that has Flow and Apex. — [Advanced]

**Principles (put these in the team's coding standards):**

| Layer | Use for | Rule |
|---|---|---|
| Before-save Flow | Same-record field defaults/derivations that admins own | Max 1–2 per object, ordered with Trigger Order |
| Before trigger (Apex) | Complex same-record logic, cross-record validation needing queries | Via handler/framework, change detection |
| Validation rules | Simple declarative validation | Bypass via Custom Permission for integration users/data loads |
| After trigger (Apex) | Related-record DML, complex roll-ups, enqueue async | One DML per object type |
| After-save Flow | Simple related-record actions, notifications, admin-owned | **Never** update the triggering record in after-save (use before-save) |
| Async (Queueable / async flow path / Platform Event) | Callouts, heavy recalculation, non-urgent work | Idempotent, with logging |

**One owner per field:** each field written by automation has exactly one automation that writes it — record that in an **automation register** (a simple table per object: name, type, timing, entry criteria, fields written, owner).

**Common patterns for coexistence:**
1. **"Apex-first" objects** (high volume, integration-heavy, e.g. Order, Case in a contact centre): all logic in one trigger framework; Flow only calls invocables or is not used on the object.
2. **"Flow-first" objects** (low volume, admin-owned, e.g. a custom request object): record-triggered flows with one Apex invocable for the complex step.
3. **Mixed**: allowed, but documented, with Trigger Order set and with a **global bypass** (Custom Permission or hierarchy Custom Setting) honoured by both flows and triggers.

```
                Opportunity save
                      |
     +----------------+------------------+
     | before-save Flow (order 10): defaults
     | Apex before trigger: OpportunityHandler.beforeUpdate()
     | Validation rules (bypass: Custom Permission)
     | Apex after trigger: rollups, enqueue ERP sync
     | after-save Flow (order 10): notify owner (no update to $Record)
     +-----------------------------------+
                      |
                commit -> Queueable (callout), PE published
```

**Follow-ups:**
- *"How do flows honour your bypass?"* — Entry condition or decision on `$Permission.Bypass_Automation` or `$Setup.Automation_Settings__c.Bypass_Flows__c`.
- *"Why not let an after-save flow update the same record?"* — It causes another save cycle, re-running triggers and validation, costing CPU and risking recursion. Before-save does it with no extra DML.

---

### Q11. How do you avoid recursion when Flow and triggers update each other? — [Advanced]

- **Change detection** (`newRec.Status__c != oldRec.Status__c`) in triggers and `ISCHANGED()` / "only when a record is updated to meet the condition requirements" in flows.
- **Static set of processed Ids** per context rather than a single static boolean (booleans break for loads > 200 records, where later chunks are skipped).
- Don't write fields that the other automation listens to unless that's the design.
- Remember workflow-style re-entry: a field update from a legacy workflow re-fires update triggers once; after-save flow updating `$Record` re-fires the whole save.

---

### Q12. When do you use Platform Events vs Queueable vs "Run Asynchronously" path for after-save work? — [Advanced]

| Option | Good for | Watch out |
|---|---|---|
| Queueable | Callouts, chaining, complex Apex; Finalizer for retry/logging | 50 enqueues per sync transaction; 1 child per queueable |
| Flow "Run Asynchronously" path | Admin-owned async actions, callouts from flow | Less control over retry; runs after commit |
| Platform Event (publish after commit) | Decoupling; multiple subscribers; retry with `EventBus.RetryableException`; cross-system | Event allocations; subscriber runs as Automated Process user (configurable for Apex triggers via `PlatformEventSubscriberConfig`); ordering per channel only |
| `@future` | Legacy simple callouts | Primitive params only, no chaining, no job Id; prefer Queueable |

---

## Section D – Trigger Architecture

### Q13. Describe a trigger framework you'd put in place. — [Intermediate]

**Goals:** one trigger per object, logic-less triggers, consistent context routing, bypass, recursion control, testability.

```apex
trigger OpportunityTrigger on Opportunity (
    before insert, before update, before delete,
    after insert, after update, after delete, after undelete) {
    new OpportunityTriggerHandler().run();
}
```

```apex
public virtual class TriggerHandler {
    private static Set<String> bypassed = new Set<String>();

    public void run() {
        String name = String.valueOf(this).substringBefore(':');
        if (bypassed.contains(name) || isDisabledByMetadata(name)) return;

        switch on Trigger.operationType {
            when BEFORE_INSERT  { beforeInsert(); }
            when BEFORE_UPDATE  { beforeUpdate(); }
            when BEFORE_DELETE  { beforeDelete(); }
            when AFTER_INSERT   { afterInsert(); }
            when AFTER_UPDATE   { afterUpdate(); }
            when AFTER_DELETE   { afterDelete(); }
            when AFTER_UNDELETE { afterUndelete(); }
        }
    }
    public static void bypass(String h)      { bypassed.add(h); }
    public static void clearBypass(String h) { bypassed.remove(h); }

    private Boolean isDisabledByMetadata(String handlerName) {
        Trigger_Setting__mdt s = Trigger_Setting__mdt.getInstance(handlerName);
        return s != null && !s.Is_Active__c;
    }
    protected virtual void beforeInsert() {}  protected virtual void beforeUpdate() {}
    protected virtual void beforeDelete() {}  protected virtual void afterInsert() {}
    protected virtual void afterUpdate() {}   protected virtual void afterDelete() {}
    protected virtual void afterUndelete() {}
}
```

**Layers:**

```
Trigger (1 per object, no logic)
   -> Handler (routes context, change detection, filters records)
        -> Service / Domain classes (business logic, reusable from LWC/REST/Batch)
             -> Selector classes (all SOQL, FLS-aware with USER_MODE where needed)
             -> Unit of Work / DML helper (one DML per object type)
```

Well-known options: Kevin O'Hara's lightweight `TriggerHandler`, **fflib Apex Enterprise Patterns** (Domain/Service/Selector/UnitOfWork), or a **metadata-driven** framework where handlers are registered in Custom Metadata (order, active flag) — useful for multiple teams/packages adding logic to one object.

> **Tie to your experience:** describe the framework you actually used, its bypass mechanism, and how you tested handlers independently.

---

### Q14. Compare simple handler vs fflib vs metadata-driven trigger frameworks. — [Advanced]

| Framework | Pros | Cons | Fits |
|---|---|---|---|
| Simple virtual handler | Easy to learn, low ceremony | Logic can bloat in one handler class | Small/medium teams |
| fflib (Domain/Service/Selector/UoW) | Strong separation, mocking via Application factory, enterprise standard | Learning curve, boilerplate | Large codebases, ISVs, multiple teams |
| Metadata-driven (handlers registered in CMDT with order) | Turn handlers on/off without deploy; multiple packages add logic to the same object; explicit order | Runtime `Type.forName` indirection; harder to trace | Multi-package / unlocked package architecture |

---

### Q15. How do you handle bypass for data loads and integrations? — [Intermediate]

Three levels, all checked by triggers **and** flows **and** validation rules:

1. **Custom Permission** (`Bypass_Automation`) in a permission set assigned to integration/data-migration users → `FeatureManagement.checkPermission('Bypass_Automation')` in Apex, `$Permission.Bypass_Automation` in flows/validation rules.
2. **Hierarchy Custom Setting** for temporary per-user/profile switches (editable in prod without deployment).
3. **Custom Metadata** `Trigger_Setting__mdt` to disable a specific handler org-wide (deployable, auditable).
4. **Static runtime bypass** (`TriggerHandler.bypass('X')`) inside code when one service intentionally saves records without re-running another handler.

**Caution:** bypass is a power tool. Log when bypass is used, and never bypass logic that maintains data integrity (e.g. roll-ups) without a post-load fix-up job.

---

## Section E – Configuration via Custom Metadata

### Q16. Custom Metadata vs Custom Settings vs Custom Labels vs Custom Objects for configuration? — [Intermediate]

| Feature | Custom Metadata Types | Custom Settings (List / Hierarchy) | Custom Labels | Custom Object |
|---|---|---|---|---|
| Records deployable / packageable | **Yes** (records are metadata) | No (data — must be loaded per env) | Yes | No |
| Read cost in Apex | `getAll()` / `getInstance()` — no SOQL consumed; plain SOQL on CMDT is also generally exempt from the query limit (exception: queries selecting long text area fields — verify) | `getInstance()` cached, no SOQL | `System.Label` | SOQL |
| Per-user / profile values | No | **Hierarchy** settings yes | Translation per language | Possible with sharing |
| Editable in prod without deploy | Yes via Setup (but it's then out of sync with source) | Yes | Yes | Yes |
| Relationships | Metadata relationships to other CMDT, objects, fields | No | No | Yes |
| Use in formulas / validation / flows | Yes (formulas via `$CustomMetadata`, flows via Get Records) | Hierarchy via `$Setup` | `$Label` | Flow Get Records |
| Best for | Mappings, routing rules, feature toggles, integration endpoints config, thresholds | Per-user bypass flags, per-user defaults | UI text, translations | Business data, large config with sharing |

**Rule of thumb:** "If it should travel with the code through environments → Custom Metadata. If it varies per user or must be changed operationally → Hierarchy Custom Setting. Secrets → **Named/External Credentials**, never CMDT or settings."

---

### Q17. Give examples of designing with Custom Metadata. — [Advanced]

1. **Field mapping for integrations:** `Integration_Field_Map__mdt` (Source_System__c, Source_Field__c, Target_Object__c, Target_Field__c, Transform__c). Generic mapper reads it; adding a field = metadata change, not code.
2. **Routing rules:** `Case_Routing_Rule__mdt` with criteria and target queue, evaluated in order.
3. **Feature toggles:** `Feature_Flag__mdt` (Is_Enabled__c) checked in code to dark-launch features.
4. **Strategy pattern registry:** `Commission_Strategy__mdt` (Product_Family__c → Apex_Class__c), instantiated with `Type.forName(...)`.
5. **Trigger handler registry** (see Q14).
6. **Thresholds** for logging level, batch sizes, retry counts.

```apex
public interface ICommissionStrategy { Decimal calculate(OpportunityLineItem li); }

public static ICommissionStrategy strategyFor(String family) {
    Commission_Strategy__mdt cfg = Commission_Strategy__mdt.getInstance(family);
    Type t = Type.forName(cfg.Apex_Class__c);
    return (ICommissionStrategy) t.newInstance();
}
```

> **Tie to your experience:** "For Zoho I kept endpoint paths and field mappings in Custom Metadata and the credentials in a Named Credential, so adding a field didn't need code."

---

### Q18. How do you test code that depends on Custom Metadata? — [Advanced]

- CMDT records **are visible in tests** (no `SeeAllData` needed), but tests shouldn't depend on specific production config values.
- Pattern: wrap access in a class with a `@TestVisible` static override (e.g. `@TestVisible static List<Feature_Flag__mdt> mockFlags;`) and construct CMDT records in memory in the test (you can instantiate `Feature_Flag__mdt` in Apex and set fields — you just can't DML them).
- Or use a mocking framework / dependency injection.

---

## Section F – Error Handling and Logging Architecture

### Q19. Design an error handling strategy for an org. — [Advanced]

**Principles:**
1. **Fail clearly for users, fail loudly for admins.** User sees a friendly message; support sees full context (stack trace, record Ids, payload, transaction Id).
2. **Catch only what you can handle.** Don't swallow exceptions; rethrow or log-and-rethrow with context.
3. **Partial success where appropriate:** `Database.insert(records, false)` and process `SaveResult` errors per record in integrations/batches; all-or-nothing for user transactions where consistency matters.
4. **Custom exception types** per domain (`IntegrationException`, `ValidationException`) to route handling.
5. **Retry only idempotent operations**, with backoff and a max count.
6. **Logs must survive rollback.** A log record inserted in the same transaction is rolled back if the transaction fails. Publish a **Platform Event** with "Publish Immediately" behaviour → a subscriber writes the `Log__c` record. This is the standard pattern.

**Where errors are handled by entry point:**

| Entry point | Handling |
|---|---|
| Trigger | `addError()` on the record/field for user-facing validation; unexpected errors logged then rethrown |
| LWC Apex method | Catch, log, throw `AuraHandledException` with a safe message; LWC shows toast via `reduceErrors` |
| Batch | Per-record `SaveResult` errors logged; `Database.RaisesPlatformEvents` → `BatchApexErrorEvent` for unhandled errors |
| Queueable | **Transaction Finalizer** (`System.attachFinalizer`) to log failures and re-enqueue with a retry count |
| Inbound REST | Return correct HTTP status + error body; log request id |
| Platform event trigger | `EventBus.RetryableException` for transient failures (limited retries), set resume checkpoint |
| Flow | Fault paths calling a logging subflow / invocable |

---

### Q20. Design a reusable logging framework. — [Advanced]

(Detailed whiteboard version also in `04-System-Design-Scenarios.md`.)

```
 Apex / Flow / LWC
       |  Logger.error(msg, ex, recordId)    (buffers in memory)
       v
 Logger.saveLog()  --> EventBus.publish(Log_Event__e) [publish immediately]
                                  |
                                  v
                 Log_Event__e trigger (Automated Process user)
                                  |
                                  v
                       Log__c  (+ Log_Entry__c children)
                                  |
        Scheduled purge batch (retention from CMDT)  |  Report/dashboard, alerts
```

**Features:** log levels controlled per user via Hierarchy Custom Setting; correlation/transaction Id across async hops (pass it into Queueables); captures `Request.getCurrent().getRequestId()` and `Quiddity` (context such as SYNCHRONOUS, BATCH, QUEUEABLE); Flow invocable `Logger.logFromFlow`; LWC logs through an Apex method; retention purge.

**Known open-source option:** *Nebula Logger* — mention it as "I'd evaluate an established open-source framework before building one".

---

### Q21. What should never be logged? — [Intermediate]

Passwords, tokens, full card numbers, session Ids, and sensitive PII (health data, government Ids) unless masked and justified. Logs often have wider visibility than the source data — apply sharing/permission sets to `Log__c`, set retention, and mask fields. Relevant for GDPR/DPDP-type compliance.

---

## Section G – Reusable Component Design

### Q22. How do you design reusable Apex? — [Intermediate]

- **Separation of concerns:** Selector (queries), Service (business operations, transaction boundary), Domain (object-specific behaviour), Controllers/entry points thin.
- **Interfaces + strategy/factory** for variation (commission strategies, integration adapters).
- **Dependency injection** for testability (pass interfaces, use `Test.isRunningTest()` sparingly — prefer injected mocks or `System.StubProvider`).
- **Bulk APIs everywhere:** methods take collections.
- **Security defaults:** `with sharing` on entry points, `WITH USER_MODE` / `AccessLevel.USER_MODE` for user-facing queries/DML; `inherited sharing` for utilities.
- **No hard-coded Ids** — use Custom Metadata, `Schema` describes, or developer names.

---

### Q23. How do you design reusable LWCs? — [Intermediate]

| Principle | Example |
|---|---|
| Presentational vs container components | `c-data-table` (dumb, takes `@api rows`, fires events) vs `c-account-dashboard` (fetches data) |
| Public API via `@api` properties/methods, communicate up with CustomEvents | `onrowselect` event with `detail` |
| Configurable via `targetConfigs` in `js-meta.xml` | Admin sets object/field set in App Builder |
| Use LDS / UI API where possible | `lightning-record-form`, `getRecord`, `updateRecord` — FLS/sharing respected, caching |
| Shared JS utility modules | `c/utils` exporting `reduceErrors`, formatters |
| Lightning Message Service | Cross-DOM communication between unrelated components |
| SLDS styling and styling hooks | No hard-coded colours; accessible |

> **Tie to your experience:** "My LWC dashboards used a reusable chart/table child component fed by a container that called cacheable Apex; filters were passed down via `@api` and changes bubbled up via events."

---

### Q24. How do you design a reusable Flow? — [Intermediate]

- **Subflows** for repeated logic (e.g. "Create Task", "Log Error").
- **Autolaunched flows with input/output variables** callable from record-triggered flows, Apex (`Flow.Interview`), or Agentforce actions.
- Avoid hard-coded Ids — use Custom Metadata lookups or developer names.
- Keep each flow single-purpose; name with object + timing + purpose.

---

## Section H – Naming Conventions

### Q25. What naming conventions would you set for a team? — [Intermediate]

| Item | Convention | Example |
|---|---|---|
| Trigger | `<Object>Trigger` | `OpportunityTrigger` |
| Handler | `<Object>TriggerHandler` | `OpportunityTriggerHandler` |
| Service / Selector / Domain | `<Object/Domain>Service`, `...Selector` | `InvoiceService`, `AccountsSelector` |
| Batch / Queueable / Schedulable | `<Purpose>Batch`, `...Queueable`, `...Scheduler` | `ArchiveCasesBatch` |
| Test class | `<ClassName>Test` | `InvoiceServiceTest` |
| Custom field API name | PascalCase with underscores between words, no abbreviations | `Contract_End_Date__c` |
| Flow | `<Object>_<Timing>_<Purpose>` | `Opportunity_BeforeSave_SetDefaults` |
| Custom Metadata | `<Purpose>__mdt`, records by DeveloperName | `Integration_Field_Map__mdt` |
| Permission set | `<Persona/Feature>` | `PS_Sales_Ops`, `PSG_Support_Agent` |
| LWC | camelCase folder → kebab-case in markup | `accountDashboard` → `<c-account-dashboard>` |
| Named Credential | `<System>_<Env-agnostic name>` | `Zoho_CRM` |

Plus: every field and object has a **Description**; every flow has a description with the owner and ticket number.

---

### Q26. Why do naming conventions matter in a design discussion? — [Intermediate]

They make the org **discoverable** (you can find all automation on an object), reduce collisions in multi-team/multi-package orgs (prefixes per team or package), and support governance tooling (static analysis rules, automation registers).

---

## Section I – Technical Debt

### Q27. How do you identify and manage technical debt in a Salesforce org? — [Advanced]

**Sources of Salesforce tech debt:**
- Legacy automation (Workflow Rules, Process Builder), multiple triggers per object
- Unused fields (500+ fields per object is a smell), unused reports/profiles
- Hard-coded Ids/URLs, logic in profiles instead of permission sets
- Code at old API versions, low/meaningless test coverage (tests with no asserts)
- Duplicated logic in Flow and Apex, Aura/Visualforce that could move to LWC
- Managed packages no longer used

**Finding it:** Optimizer report / Salesforce Optimizer (verify current availability), Health Check (security), static code analysis (**Salesforce Code Analyzer**, PMD rules), Field usage analysis tools, Flow Trigger Explorer, debug logs for CPU hotspots, Setup Audit Trail.

**Managing it:**
1. Keep a **tech-debt backlog** with impact × effort scoring.
2. Allocate a fixed share of each sprint (e.g. 10–20%).
3. "Boy-scout rule": improve what you touch.
4. Track metrics: CPU time on key objects, number of automations per object, coverage with asserts, open code-analyzer violations.

---

### Q28. When is taking on technical debt acceptable? — [Intermediate]

When it's **deliberate and recorded**: e.g. a hard deadline, so you ship a simpler Flow knowing it won't scale beyond X records — and you log an ADR / backlog item with the trigger condition for revisiting ("when volume exceeds 50K/day, move to Batch"). Unrecorded debt is the problem.

---

## Section J – Documentation: ADRs and TDDs

### Q29. What is an Architecture Decision Record (ADR)? — [Intermediate]

A short document capturing **one significant decision**, its context and consequences. Stored in Git next to the code (e.g. `docs/adr/0007-use-platform-events-for-erp-sync.md`). Immutable once accepted — superseded by a new ADR rather than edited.

**Template:**

```markdown
# ADR-0007: Use Platform Events + Queueable for ERP order sync

Status: Accepted (2026-03-02)        Supersedes: ADR-0003
Context:
  Orders must reach SAP within 5 minutes. Peak 20K orders/day.
  Synchronous callouts from triggers are not allowed; we need retries.
Decision:
  Publish Order_Sync__e after commit; Apex subscriber enqueues a Queueable
  that calls SAP via Named Credential; Finalizer handles retries (max 3).
Alternatives considered:
  - Outbound Messages: no transformation, limited payload control
  - MuleSoft: not licensed yet
  - Batch every 15 min: misses the 5-minute SLA
Consequences:
  + Decoupled, retryable, observable via Log__c
  - Event allocation must be monitored; ordering only per channel
```

---

### Q30. What goes into a Technical Design Document (TDD)? — [Intermediate]

| Section | Content |
|---|---|
| Overview & scope | Business problem, in/out of scope, user stories referenced |
| Requirements | Functional + non-functional (volume, latency, availability, security) |
| Data model | ERD, new objects/fields, relationships, sharing model, data volumes |
| Automation design | Per object: flows, triggers, order, async |
| Integration design | Pattern, direction, frequency, auth, payloads, error handling, retries |
| Security | Profiles/permission sets, OWD, sharing rules, FLS, encryption |
| UI | LWCs, pages, Experience Cloud |
| Non-functional | Limits analysis, LDV considerations, performance tests |
| Testing approach | Unit, integration, UAT, performance |
| Deployment | Components list, order, pre/post steps, data migration, rollback |
| Open issues / risks / ADR links | |

---

### Q31. How do you keep documentation alive? — [Intermediate]

Store it in the repo (Markdown + mermaid diagrams), make "update docs/ADR" part of the Definition of Done and PR template, generate metadata docs where possible, and keep field/flow descriptions filled in the org itself.

---

## Quick Revision Table

| Topic | One-liner to remember |
|---|---|
| Clicks vs code | Simplest tool that is reliable at scale, testable, and maintainable by the owning team |
| Order of execution | Before-save flow → before trigger → validation → after trigger → after-save flow → commit → async |
| Same-record updates | Before-save flow or before trigger — never after-save update of `$Record` |
| Triggers | One per object, logic-less, handler + service + selector, bypass + change detection |
| Config | CMDT = deployable config; Hierarchy CS = per-user switches; Named Credentials = secrets |
| Logging | Buffer → Platform Event (publish immediately) → `Log__c`; survives rollback |
| Async errors | Finalizers (Queueable), `BatchApexErrorEvent` (Batch), `RetryableException` (PE triggers) |
| Tech debt | Visible backlog, fixed sprint budget, metrics |
| ADR | One decision, context, alternatives, consequences, in Git |
