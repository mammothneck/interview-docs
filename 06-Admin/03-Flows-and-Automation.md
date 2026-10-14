# 03 – Flows & Automation

> Flow is now Salesforce's primary declarative automation tool. Developer interviews test whether you know **when Flow is enough, when Apex is needed, and how they interact** (order of execution, bulkification, invocable methods, transactions).
> Tags: **[Basic] [Intermediate] [Advanced]**

---

## Table of Contents

1. [Flow Types](#1-flow-types) – Q1–Q12
2. [Workflow Rules & Process Builder Retirement](#2-workflow-rules--process-builder-retirement) – Q13–Q17
3. [Flow vs Apex](#3-flow-vs-apex) – Q18–Q21
4. [Flow Building Blocks & Best Practices](#4-flow-building-blocks--best-practices) – Q22–Q31
5. [Fault Handling](#5-fault-handling) – Q32–Q35
6. [Bulkification & Limits](#6-bulkification--limits) – Q36–Q42
7. [Flow ↔ Apex Integration](#7-flow--apex-integration) – Q43–Q50
8. [Subflows, Transactions & Order of Execution](#8-subflows-transactions--order-of-execution) – Q51–Q58
9. [Debugging & Testing Flows](#9-debugging--testing-flows) – Q59–Q63
10. [Approval Processes & Flow Approvals](#10-approval-processes--flow-approvals) – Q64–Q71
11. [Other Automation Tools](#11-other-automation-tools) – Q72–Q76

---

## 1. Flow Types

### Q1. What types of flows are there? [Basic]

| Flow Type | Trigger | Has UI? | Typical Use |
|---|---|---|---|
| **Screen Flow** | User (button, action, Lightning page, utility bar, Experience site, LWC `lightning-flow`) | ✅ | Guided wizards, intake forms |
| **Record-Triggered Flow** | Record create/update/delete | ❌ | Field updates, related record automation |
| **Schedule-Triggered Flow** | Date/time + frequency (once/daily/weekly), optional record batch | ❌ | Nightly jobs, reminders |
| **Platform Event–Triggered Flow** | Platform event message received | ❌ | Event-driven integrations |
| **Autolaunched Flow (No Trigger)** | Invoked by Apex, REST API, other flows (subflow), buttons, processes | ❌ | Reusable logic, called from Apex |
| **Orchestration** (Record-triggered / Autolaunched) | Record or invocation | Stages & steps with interactive (screen) steps assigned to users/groups/queues | Multi-user, multi-step processes |
| **Approval Orchestration** (Flow Approval Processes) | Record-triggered or autolaunched | Approval steps with work items | Modern approvals built on Orchestrator |
| Specialized types | e.g., Field Service mobile flows, Contact Center/Omni flows, **Agentforce agent actions** (autolaunched flows used as agent actions), Template-triggered prompt flows | Varies | Cloud-specific |

---

### Q2. Explain before-save vs after-save record-triggered flows. [Intermediate]

In Flow Builder the options are **"Fast Field Updates"** (before-save) and **"Actions and Related Records"** (after-save).

| | Before-Save (Fast Field Updates) | After-Save (Actions & Related Records) |
|---|---|---|
| When | Before the record is saved (before Apex before-triggers) | After save, after Apex after-triggers (not committed) |
| Update triggering record | Assign to `$Record` directly — **no DML** needed | Requires Update Records (extra DML, re-fires automation) |
| Create/update/delete other records | ❌ | ✅ |
| Actions (email, Apex, subflow) | ❌ (no actions/subflows) | ✅ |
| Record Id available on create | ❌ (`$Record.Id` null on insert) | ✅ |
| Scheduled paths / async path | ❌ | ✅ |
| Performance | ~10x faster than after-save updates (Salesforce's guidance) | Slower |
| Custom Error element | ✅ | ✅ |

Rule of thumb: **same-record field updates → before-save**; anything else → after-save.

---

### Q3. What are the entry conditions and "When to Run" options? [Basic]

- Trigger: **A record is created**, **updated**, **created or updated**, or **deleted** (delete = before-delete only).
- Entry conditions: All/Any/Custom logic or formula.
- For updates: **"Only when a record is updated to meet the condition requirements"** (like `ISCHANGED` semantics – fire once when criteria become true) vs **"Every time a record is updated and meets the condition requirements"**.
- Use `$Record__Prior` to compare old values (like `Trigger.oldMap`).

**Gotcha:** "Every time" + an Update Records element on the same object can cause recursion/repeated processing.

---

### Q4. What is `$Record__Prior`? [Basic]

The prior values of the triggering record in update flows (null on create). Example decision: `{!$Record.StageName} != {!$Record__Prior.StageName}` → stage changed. Equivalent to `Trigger.oldMap.get(id)` in Apex.

---

### Q5. What are scheduled paths in record-triggered flows? [Intermediate]

After-save flows can have **Scheduled Paths** that run relative to a date/time field or the trigger time (e.g., "3 days after `Application.Submitted_Date__c`" or "1 hour before `Event.StartDateTime`").

- Executes asynchronously in batches (batch size configurable, default 200).
- Scheduled paths require the flow to run **"Only when a record is updated to meet the condition requirements"** (or on create). If the record is later updated so that it **no longer meets the entry conditions**, the pending scheduled path is **cancelled**.
- Monitor pending items under **Setup → Paused and Failed Flow Interviews** (Waiting interviews) / Scheduled Jobs.
- Runs as the **Automated Process** user.

---

### Q6. What is the "Run Asynchronously" path? [Intermediate]

An after-save path that runs **after the transaction commits**, in a separate transaction (like a Queueable). Use it for **callouts** (HTTP Callout action or invocable Apex with callout=true), heavy processing, or operations that would cause mixed DML. It has its own governor limits.

---

### Q7. What is a schedule-triggered flow and its limits? [Intermediate]

Runs at a specified start date/time and frequency (Once, Daily, Weekly). Optionally specify an object + filter → the flow runs **one interview per record** (batched in groups of 200 per transaction automatically).

Limits/notes:
- Org limit on schedule-triggered interviews per 24 hours: the greater of **250,000** or **number of user licenses × 200**.
- Runs as the **Automated Process** user.
- Hourly frequency isn't natively available — use Apex scheduled jobs or multiple flows for that.
- Don't put a Get Records of the same object inside — each record is already the `$Record`.

---

### Q8. When would you use a platform event–triggered flow? [Intermediate]

When an external system or Apex publishes a platform event (e.g., `Payment_Received__e`) and you want declarative processing: update student balance, create task. Runs as the **Automated Process** user, asynchronously, in its own transaction. Note: **Change Data Capture** events are consumed with Apex change-event triggers or external subscribers (Pub/Sub API), not platform event–triggered flows.

Use cases: decoupling, retry semantics, high-volume integration fan-out.

---

### Q9. What is Flow Orchestration? [Advanced]

A tool for **multi-step, multi-user** processes organized as **Stages** (sequential) containing **Steps** (parallel or sequential):
- **Interactive steps** – assign a screen flow to a user/group/queue; appears as a **Work Item** on a Lightning page (Orchestration Work Guide component).
- **Background steps** – run autolaunched flows.
- Entry/exit criteria per stage/step.

Use case: student onboarding — Admissions verifies documents → Finance sets up fees (in parallel with IT account creation) → Advisor welcome call.

Licensing: Orchestration has historically required add-on licensing beyond a free allotment of runs — check current entitlements for your org before proposing it.

---

### Q10. How do you launch a screen flow? [Basic]

- Quick action / button on a record page (Flow action).
- Lightning App Builder **Flow component** on a page (pass `recordId`).
- Utility bar.
- Experience Cloud page.
- From LWC via `lightning-flow` component (`flowApiName`, `flowInputVariables`).
- URL: `/flow/MyFlow?recordId=...&retURL=...`.
- Dynamic actions + Dynamic Forms combos.

---

### Q11. What are reactive screens? [Intermediate]

Screen components that update **in real time** based on other components on the same screen (e.g., a formula display that changes as the user types, conditional visibility, lookups filtered by another field) without navigating Next. Built out over several releases; also supports **screen actions** in newer releases to run autolaunched flows from a screen without navigation (verify in your release).

---

### Q12. Can you embed an LWC in a screen flow? [Intermediate]

Yes — expose the LWC with target `lightning__FlowScreen` in its `js-meta.xml` and `@api` properties as inputs/outputs. Use `FlowAttributeChangeEvent` to push values back, and `FlowNavigationNextEvent` etc. to navigate. Implement `@api validate()` to block navigation on invalid input.

```xml
<targets><target>lightning__FlowScreen</target></targets>
<targetConfigs>
  <targetConfig targets="lightning__FlowScreen">
    <property name="studentId" type="String" role="inputOnly"/>
    <property name="selectedCourseId" type="String"/>
  </targetConfig>
</targetConfigs>
```

---

## 2. Workflow Rules & Process Builder Retirement

### Q13. What's the status of Workflow Rules and Process Builder? [Basic]

- Salesforce announced retirement in 2021 ("Flow is the future").
- **Creation blocked**: Users can no longer create new Workflow Rules or Process Builder processes (blocked progressively from around Winter '23 onwards).
- **End of Support: December 31, 2025.** As of today (Oct 2026), existing workflow rules and processes **still run**, but they are **unsupported** — no bug fixes, no customer support for issues. Salesforce strongly recommends migrating.
- Existing ones can still be activated/deactivated/edited in a limited way; treat them as technical debt.

Interview phrasing: "WFR & PB reached end of support on 31 Dec 2025; they keep executing but aren't supported, so every org should migrate to record-triggered flows."

---

### Q14. How do you migrate Workflow Rules/Process Builders to Flow? [Intermediate]

1. **Inventory**: list all active WFRs and PBs per object (Setup lists; or Metadata API / Tooling API queries; tools like the **Migrate to Flow** tool in Setup).
2. **Use the Migrate to Flow tool** (Setup → Migrate to Flow): converts WFRs and (most) PBs into record-triggered flows. Supports field updates, email alerts, and time-based actions (→ scheduled paths); it lists any actions it can't convert. Review unsupported actions it flags.
3. **Consolidate** per object: design by trigger context — typically one before-save flow for field updates and a small number of after-save flows (use Flow Trigger Explorer + trigger order).
4. **Convert field updates** to **before-save** flows where possible (performance).
5. **Recreate time-based actions** as **scheduled paths**; pending time-based workflow actions **won't** migrate — plan cut-over (wait for queue to drain or recreate).
6. **Test** in sandbox: unit tests (Apex tests covering DML that fires them) + flow tests; regression for order-of-execution differences (WFR field updates re-fire triggers once; flows behave differently).
7. **Deploy** flows inactive → activate flows and deactivate WFR/PB in the same window.
8. **Monitor** failed flow interviews/error emails post go-live.

---

### Q15. What behavioral differences should you watch for when migrating? [Advanced]

- **Re-evaluation**: WFR field updates cause before/after update triggers to fire one more time (and re-evaluate workflows if "Re-evaluate Workflow Rules after Field Change"); a before-save flow doesn't cause re-fire. Apex logic relying on that second pass may break.
- **Order**: WFR runs before processes and after-save flows in the order of execution; your new flow may run at a different point.
- **"Criteria evaluated: created, and any time it's edited to subsequently meet criteria"** maps to "Only when a record is updated to meet the condition requirements".
- **Formula criteria** with `ISCHANGED/PRIORVALUE` translate to `$Record__Prior` comparisons.
- **Time-based queue** items don't migrate.
- **Running user**: time-based workflow ran as the user who triggered or the default workflow user; scheduled paths run as Automated Process user — affects `CreatedBy` and email senders.

---

### Q16. Why did Salesforce retire them? [Basic]

To consolidate on **one** declarative engine (Flow) with better performance (before-save), richer capabilities (loops, collections, screens, error handling, debugging), and one place to manage automation — reducing order-of-execution complexity and maintenance cost.

---

### Q17. What happens to Outbound Messages? [Intermediate]

Outbound Messages were a workflow action. Flow can now send outbound messages as an action in record-triggered flows (supported via the "Outbound Message" action). Alternatives: **platform events**, **Change Data Capture**, Flow **HTTP Callout** actions, or Apex callouts.

---

## 3. Flow vs Apex

### Q18. How do you decide between Flow and Apex? [Intermediate]

| Prefer **Flow** when | Prefer **Apex** when |
|---|---|
| Logic is straightforward: field updates, create related records, notifications | Complex logic: heavy data transformation, maps across many objects, recursion control, complex error handling |
| Admins need to maintain it | High-volume / performance-sensitive (bulk data loads, LDV) |
| Same-record updates (before-save flow is very fast) | Complex callouts (auth, retries, JSON parsing) — though Flow HTTP Callout handles simple ones |
| Guided UI (screen flows) | Sophisticated UI (LWC) or reusable services |
| Org has a "clicks before code" governance | Need **unit testing** with strong assertions and mocks |
| | Transaction control (savepoints/rollback, partial success via `Database` methods) |
| | Sharing-sensitive logic needing explicit `with sharing`/user mode semantics |
| | Platform features not in Flow (e.g., some describe/metadata, complex SOSL, custom locking `FOR UPDATE`) |

Hybrid is common: **Flow orchestrates, Apex does the heavy lifting** via `@InvocableMethod`.

**Key governance point:** decide **one primary automation approach per object** (or clearly separated responsibilities) to keep order of execution predictable. Many teams use a trigger framework + before-save flows for simple field defaults.

---

### Q19. Can a flow and a trigger on the same object coexist? Problems? [Intermediate]

Yes, but:
- Order: before-save flows run **before** before-triggers; after-save flows run **after** after-triggers (and after workflow/process). Hard to reason about if both update the same fields.
- Recursion: after-save flow updating the record → triggers fire again.
- Debugging across two tools is harder.
- Governor limits are **shared** in the transaction.
Mitigate: document per-object automation map, use Flow Trigger Explorer, keep a trigger handler bypass mechanism that also covers flows (custom permission checked in flow entry conditions).

---

### Q20. Are flows slower than Apex? [Intermediate]

Before-save flows are very efficient (Salesforce published they're significantly faster than after-save flows and comparable to Apex before triggers for simple updates). After-save flows with many elements and DML can be slower than optimized Apex, especially at high volume or complex loops. For LDV and complex processing, Apex is typically more efficient and controllable.

---

### Q21. Your org has 15 record-triggered flows on Account. Is that a problem? [Advanced]

Not inherently — Salesforce's current guidance moved away from "one flow per object" to **multiple well-scoped flows with tight entry conditions**, ordered via **Trigger Order** (1–2000) and visible in **Flow Trigger Explorer**. Problems arise when:
- Entry conditions are broad (all flows run on every save).
- Several flows update the same fields (conflicts).
- Many after-save flows each do DML on the same record (recursion & CPU).
Review: consolidate same-record updates into before-save flows, narrow entry criteria, set explicit order.

---

## 4. Flow Building Blocks & Best Practices

### Q22. List common Flow elements. [Basic]

| Category | Elements |
|---|---|
| Interaction | Screen, Action (Apex, email, quick actions, Send Custom Notification, HTTP Callout, Post to Chatter, Submit for Approval, Prompt templates/Agentforce actions), Subflow |
| Logic | Assignment, Decision, Loop, Collection Sort, Collection Filter, **Transform** (map/aggregate collections), Wait (in certain flow types), Custom Error |
| Data | Create Records, Update Records, Get Records, Delete Records, Roll Back Records |
| Resources | Variables, Constants, Formulas, Text Templates, Choices (static/record/picklist/collection choice sets), Stages |

---

### Q23. What's the "no DML/SOQL inside loops" rule in Flow? [Basic]

Same as Apex: never put Get/Create/Update/Delete Records inside a Loop. Instead:
1. Get all needed records once (filter with `IN` collection condition — Get Records supports "In" operator).
2. Loop and **Assign** modified records to a collection variable.
3. Do one **Update Records** with the collection after the loop.

```
Get Records (Enrollments for Program)  ──►  Loop  ──►  Assignment (set Status, add to coll)
                                              │
                                              └─► After Last ─► Update Records (collection)
```

Flow Builder now shows warnings for DML/queries in loops.

---

### Q24. How does a record-triggered flow handle bulk (e.g., 200 records via Data Loader)? [Intermediate]

The runtime **bulkifies** automatically: interviews for the batch are executed together, and each Get/Create/Update element is batched across interviews where possible (e.g., 200 Update Records elements on `$Record` become one DML). This is why elements outside loops are fine — but elements **inside loops** are executed per iteration per interview and can still blow limits.

---

### Q25. What is the Transform element? [Intermediate]

Maps data from one collection/structure to another (e.g., Opportunity Line Items → Asset records; Apex-defined types → records), with field mapping and aggregate functions (count/sum) — reducing the need for Loop + Assignment patterns.

---

### Q26. Collection Filter and Collection Sort — why use them? [Basic]

To filter/sort records in memory without another Get Records query — saves SOQL queries and simplifies loops (e.g., filter enrollments where Status = Active from a collection already fetched).

---

### Q27. How do you avoid hardcoding IDs in flows? [Basic]

- Get Records for record types (by DeveloperName), queues/groups (by DeveloperName), users.
- Use `$Setup` (hierarchy custom settings), Custom Metadata (Get Records on `__mdt`), `$Label`, `$Permission`, constants.
- Record Type: in entry criteria, use `$Record.RecordType.DeveloperName`.

---

### Q28. Flow naming and design best practices? [Intermediate]

- Naming convention: `Object_TriggerType_Purpose` (e.g., `Application_BeforeSave_SetDefaults`).
- Descriptions on every element; versions with release notes.
- Small, focused flows + subflows for reuse.
- Tight entry conditions; use "only when updated to meet condition" to avoid re-runs.
- Avoid hardcoded IDs.
- **Fault paths** on every DML/action.
- Bypass mechanism via custom permission in entry conditions (`NOT({!$Permission.Bypass_Flows})`).
- Keep flows in source control (SFDX) and deploy via CI like code.
- Test with Flow tests + Apex tests.

---

### Q29. What are Get Records options you should know? [Basic]

- Conditions (AND/OR/custom logic, `IN` operator).
- Sort, Number of records: only first vs all.
- **Store all fields** vs **choose fields** (choose fields for performance and to avoid "field not accessible" when running in user mode).
- "When no records are returned" handling — check for null with a Decision.

---

### Q30. What is a Wait element and in which flow types? [Intermediate]

Pauses an interview until a time or a platform event condition (e.g., wait 2 days, or until `Document_Received__e`). Available in autolaunched flows (not record-triggered — those use scheduled paths) and orchestrations. Paused interviews appear in Setup → Paused and Failed Flow Interviews. Newer "Wait for Conditions/Amount of Time" variants exist.

---

### Q31. How do you send emails from a flow? [Basic]

- **Send Email** core action (text body, recipients, sender options; can log as activity).
- **Email Alert** action (uses an email template defined in Setup).
- In newer releases, the **Send Email** action supports Lightning email templates.
Watch for email limits (single email limits per day) and deliverability settings in sandboxes.

---

## 5. Fault Handling

### Q32. What is a fault path? [Basic]

A connector from an element (DML, Get Records, actions) that runs when that element fails. Without it, the flow fails, the transaction rolls back (for record-triggered flows the user sees an "unhandled fault" error) and the flow's last modifier/admin receives an error email.

Fault path best practices:
- Log the error (`{!$Flow.FaultMessage}`) into a custom **Error_Log__c** object or publish a platform event (published events with "Publish Immediately" survive rollback).
- Show a friendly message in screen flows.
- In record-triggered flows, use a **Custom Error** element to display a clean message to the user and roll back.

---

### Q33. Does logging an error in a fault path survive rollback? [Advanced]

If the fault path does a **Create Records** for `Error_Log__c` and then the flow *also* fails / the transaction rolls back, the log is rolled back too. Options:
- Publish a **platform event** configured with **Publish Immediately** behavior; a subscriber (trigger/flow) writes the log in a separate transaction.
- In screen flows, the fault path ends gracefully (no rollback of the log as the transaction completes) — but earlier DML in the same transaction is committed too unless you use **Roll Back Records** element.

---

### Q34. What is the Roll Back Records element? [Intermediate]

In screen flows (and some contexts), rolls back all pending record changes in the current transaction — e.g., in a fault path to undo partially created records before showing an error.

---

### Q35. Who gets flow error emails? [Basic]

By default, the user who last modified the flow (or Apex exception email recipients, based on Process Automation Settings → "Send Flow Error Email To": the last modifier or Apex exception email recipients). Configure in **Setup → Process Automation Settings**.

---

## 6. Bulkification & Limits

### Q36. Do flows share governor limits with Apex? [Intermediate]

Yes. A record-triggered flow runs in the **same transaction** as the triggering DML and shares limits: **100 SOQL queries (sync), 150 DML statements, 10,000 DML rows, 50,000 queried rows, 10s CPU (sync)** etc. A trigger + 3 flows on the same object all consume from the same pool.

---

### Q37. What flow-specific limits exist? [Intermediate]

- Historically "2,000 executed elements per interview" — **removed** in Spring '23 (now bounded by CPU time and other governor limits).
- Max versions per flow: 50.
- Schedule-triggered flow interviews per 24h: greater of 250,000 or 200 × user licenses.
- Paused interview limits (e.g., number of waiting interviews per org).
- Flow interview size limits for variables (large collections increase heap).
- Duplicate updates: one record updated multiple times in a transaction can hit "too many updates" scenarios.
- Scheduled path batch sizes (default 200).

---

### Q38. You get "Number of iterations exceeded" or CPU timeout in a flow. Fix? [Intermediate]

- Remove DML/Get Records from loops.
- Narrow entry criteria.
- Use Collection Filter/Transform instead of nested loops.
- Move heavy work to the **Run Asynchronously** path or scheduled path.
- Replace with invocable Apex using maps for O(n) processing.
- Check for **recursion** (flow updating the record that re-triggers itself or a trigger).

---

### Q39. How do you prevent recursion in record-triggered flows? [Intermediate]

- Use before-save for same-record updates (no re-trigger).
- Entry criteria "Only when a record is updated to meet the condition requirements".
- Compare `$Record` vs `$Record__Prior` for the specific fields.
- Avoid updating the triggering record in after-save; if necessary, include a guard field/condition.
- Note: a record-triggered flow updating the same record can re-trigger itself; Salesforce limits recursion depth, but don't rely on it.

---

### Q40. What happens if a record-triggered flow fails during a Data Loader load of 10,000 records? [Advanced]

Data Loader sends records in batches (default 200 per transaction with the SOAP API; Bulk API chunks internally). An unhandled flow fault fails the records in that chunk — the API reports them as errors in Data Loader's error file. (The platform may retry failed chunks in smaller groups so that good records still save, but don't design around that.) Practical answer: add fault paths / Custom Error elements so only the bad records fail with a clear message, and use a custom-permission bypass for migration users.

---

### Q41. Can Get Records query > 50,000 records in flows? [Basic]

No — same 50,000 rows queried limit. For large processing use schedule-triggered flows (record-batched) or Batch Apex.

---

### Q42. How do you make a flow "bulk safe" when calling Apex? [Advanced]

Invocable methods receive a **List** — the flow runtime batches all interviews' inputs into a single call. Write the invocable to process the whole list with set-based logic (one query for all inputs, one DML). Never assume the list size is 1.

---

## 7. Flow ↔ Apex Integration

### Q43. How do you call Apex from a flow? [Intermediate]

With `@InvocableMethod`:

```apex
public with sharing class EnrollmentActions {

    public class Request {
        @InvocableVariable(label='Learner Id' required=true)
        public Id learnerId;
        @InvocableVariable(label='Course Offering Id' required=true)
        public Id courseOfferingId;
    }

    public class Result {
        @InvocableVariable(label='Success') public Boolean success;
        @InvocableVariable(label='Message') public String message;
    }

    @InvocableMethod(
        label='Enroll Learner'
        description='Creates enrollment and validates capacity'
        category='Education'
    )
    public static List<Result> enroll(List<Request> requests) {
        // Bulk-safe: collect ids, query once, DML once
        Set<Id> offeringIds = new Set<Id>();
        for (Request r : requests) offeringIds.add(r.courseOfferingId);
        Map<Id, CourseOffering> offerings = new Map<Id, CourseOffering>(
            [SELECT Id, Capacity__c, Enrolled_Count__c FROM CourseOffering
             WHERE Id IN :offeringIds WITH USER_MODE]
        );
        List<Result> results = new List<Result>();
        // ... build records, Database.insert(list, false), map results back in order
        return results; // MUST be same size & order as requests
    }
}
```

Rules:
- **One** `@InvocableMethod` per class; must be `public` or `global` `static`.
- Single parameter: `List<T>` (primitives, sObjects, or a class with `@InvocableVariable` members) — or `List<List<T>>` for collections per interview.
- Returns `List<T>` with **one output per input, same order**.
- `callout=true` attribute if it makes callouts (lets Flow know; still can't callout after DML in same transaction — use async path).
- Can't be used in triggers directly; it's the entry point for Flow, REST (`/actions/custom/apex/`), and Agentforce actions.
- Same pattern exposes Apex as **Agentforce agent actions** — relevant to your Agentforce experience (the invocable's label/description become the action's instructions for the agent).

---

### Q44. What is `@InvocableVariable` and supported types? [Intermediate]

Marks a public member variable of a wrapper class used as invocable input/output. Attributes: `label`, `description`, `required`, `placeholderText`. Supported: primitives, sObjects, Lists of those, Apex-defined types… (generic `Object` isn't supported). Use wrapper classes to accept multiple inputs per interview.

---

### Q45. What are Apex-defined types in Flow? [Advanced]

Apex classes whose public fields are annotated `@AuraEnabled` can be used directly as **Flow variables** ("Apex-Defined" data type) — useful to parse JSON from callouts into structured data in flows, or for HTTP Callout responses (Flow's HTTP Callout action generates external service types automatically).

---

### Q46. How do you call a flow from Apex? [Intermediate]

```apex
Map<String, Object> inputs = new Map<String, Object>{
    'recordId' => app.Id,
    'notifyAdvisor' => true
};
// Dynamic (recommended — no compile-time dependency)
Flow.Interview interview = Flow.Interview.createInterview('Application_Submit_Flow', inputs);
interview.start();
Object outcome = interview.getVariableValue('outcomeMessage'); // must be "Available for output"

// Static (compile-time dependency on the flow)
Flow.Interview.Application_Submit_Flow f = new Flow.Interview.Application_Submit_Flow(inputs);
f.start();
```

Notes:
- Only **autolaunched** flows (no screens) can be started from Apex.
- Runs synchronously in the same transaction (shares limits).
- Namespaced: `Flow.Interview.createInterview('ns', 'FlowName', inputs)`.
- Variables must be marked "Available for input/output".

---

### Q47. How do you call a flow from LWC? [Intermediate]

Embed `<lightning-flow flow-api-name="Enroll_Student" flow-input-variables={inputs} onstatuschange={handleStatus}></lightning-flow>` for screen flows. For autolaunched logic, call an Apex method that starts the interview.

---

### Q48. How do you test flows? [Intermediate]

1. **Flow Tests** (Flow Builder → Test): record-triggered flows (create/update/delete triggers), set initial record values and assertions; run in CLI via `sf flow run test` / included in deployments with test levels in recent releases (verify your team's process).
2. **Apex tests** that perform DML and assert flow outcomes — still the most robust. Note: flows don't count toward the 75% Apex coverage requirement; an optional org setting can require flow test coverage when deploying flows as active.
3. **Debug** in Flow Builder (with rollback mode).

---

### Q49. How do you handle callouts from flows? [Intermediate]

- **HTTP Callout** action (declarative; uses Named Credential + auto-generated External Service from a sample JSON/OpenAPI).
- **External Services** (register OpenAPI spec → invocable actions).
- **Invocable Apex** with `callout=true`.
- From record-triggered flows: put callouts in the **Run Asynchronously** path (no callouts allowed before commit when DML pending). In screen flows, callouts are allowed between screens; avoid DML before callouts in the same transaction (or use "Transaction control" options on actions in screen flows to run in a new transaction).

---

### Q50. Can a flow call another flow from a different type? [Intermediate]

Subflows: Screen flows can call screen or autolaunched flows; autolaunched and record-triggered flows can call **autolaunched** flows (no screens). In record-triggered flows, subflows are available in **after-save** flows (not before-save).

---

## 8. Subflows, Transactions & Order of Execution

### Q51. Why use subflows? [Basic]

Reuse (e.g., "Create Audit Log", "Send Notification"), readability, separate testing, team ownership. Pass inputs/outputs via variables marked available for input/output.

Gotcha: subflow runs in the same transaction — its limits add to the parent's.

---

### Q52. Where do flows fit in the order of execution? [Advanced]

Simplified order on save (from Salesforce's "Triggers and Order of Execution"):

1. Load original record / initialize new record values.
2. System validation (UI: required fields, field formats; API: limited).
3. **Before-save record-triggered flows.**
4. **Apex before triggers.**
5. System validation again + **custom validation rules**.
6. **Duplicate rules.**
7. Save to database (no commit).
8. **Apex after triggers.**
9. Assignment rules.
10. Auto-response rules.
11. **Workflow rules** (legacy) — field updates re-run before/after update triggers once.
12. Escalation rules.
13. **Processes (Process Builder) and flows launched by processes / workflow** (legacy).
14. **After-save record-triggered flows.**
15. Entitlement rules.
16. Roll-up summary recalculation on parent → parent goes through its own save; then grandparent.
17. Criteria-based sharing evaluation.
18. **Commit.**
19. Post-commit: emails sent, async Apex (future/queueable) and flow **Run Asynchronously** paths enqueued, scheduled paths scheduled.

Interview tip: memorize the **bold** items and the "before-save flow → before trigger → validation → after trigger → after-save flow → rollups → commit" spine.

---

### Q53. What's Flow Trigger Order and Flow Trigger Explorer? [Intermediate]

- **Trigger Order** (1–2000) on record-triggered flows defines execution order among flows of the same object & timing (before/after). Ties are broken by API name/creation order, so set explicit, gapped values (10, 20, 30…).
- **Flow Trigger Explorer**: Setup tool showing all record-triggered flows for an object by trigger type and order — great for audits and debugging.

---

### Q54. Is a screen flow one transaction? [Advanced]

No. A screen flow's transaction **ends at each screen** (or local action/pause). DML before Screen 2 is committed when the screen renders. So:
- If something fails on Screen 3, earlier records already exist — use Roll Back Records or design creation at the end.
- Governor limits reset per transaction segment.
- Actions in screen flows can be configured to run "Always start a new transaction" / "Always continue in current transaction" / "Let the flow decide" (transaction control settings on actions).

---

### Q55. What's the transaction boundary for record-triggered flows? [Intermediate]

Synchronous parts (before-save, after-save immediate path) run in the triggering transaction. **Run Asynchronously** and **scheduled paths** run in separate transactions after commit — failure there does **not** roll back the original record.

---

### Q56. Can a record-triggered flow run on delete? What can it do? [Intermediate]

Yes — **before delete** only (record still accessible as `$Record`). Use it to clean up related records, block deletion with Custom Error, or log. There's no after-delete or undelete flow trigger — use Apex for undelete.

---

### Q57. Mixed DML in flows? [Advanced]

Updating setup objects (User, Group, PermissionSetAssignment) and non-setup objects in the same transaction causes `MIXED_DML_OPERATION`. In flows, separate them: use the **async path**, a scheduled path, or an invocable Apex method that enqueues a Queueable.

---

### Q58. How do flows respect sharing when invoked from Apex? [Advanced]

Flows started from Apex run in system context by default unless the flow's run mode setting says otherwise — consider setting the flow's "How to Run" explicitly. Similarly, invocable Apex runs per its own sharing keyword (`with sharing` recommended).

---

## 9. Debugging & Testing Flows

### Q59. How do you debug a flow? [Basic]

- **Debug** button in Flow Builder: set input variables/`$Record` values, run as another user (if enabled in Process Automation Settings), **rollback mode** for record-triggered/autolaunched flows, view element-by-element debug details, governor limit usage.
- **Debug logs** with `Workflow` category set to FINER/FINEST shows flow execution (`FLOW_START_INTERVIEW`, `FLOW_ELEMENT_*`).
- **Paused and Failed Flow Interviews** list in Setup (resume/delete paused ones; inspect failed).
- **Flow error emails** contain the interview path.
- **Flow Trigger Explorer** to see what fires.
- Newer releases: debug **scheduled paths** and record-triggered flows directly with test record selection; **Automation Lightning App** (centralized monitoring) — verify availability.

---

### Q60. A flow works in debug but fails for users. Why? [Intermediate]

- Debug ran as admin (system), user lacks object/FLS access (screen flow in user context).
- User lacks "Run Flows" permission or the flow access isn't granted via profile/PS (if "Override default behavior and restrict access to enabled profiles or permission sets" is set).
- Data differences (nulls not handled).
- Record-triggered flow in production fires with bulk records (debug was single).
- Validation rules or other automation in the real transaction.

---

### Q61. How do you find which automation updated a field unexpectedly? [Intermediate]

- Field History Tracking (who/when — but "who" will be the user, not the automation).
- Debug log of the reproducing transaction (look for `FLOW_ELEMENT`, `CODE_UNIT_STARTED` lines).
- Flow Trigger Explorer for the object.
- Search metadata (VS Code: grep the field API name across `flows/`, `classes/`, `triggers/`, `workflows/`).
- Setup → "Where is this used?" on the field.

---

### Q62. What are flow tests limitations? [Intermediate]

Flow tests support record-triggered flows (create/update, and more types over time). They can't test all elements (e.g., some actions/callouts), and don't replace Apex tests for complex scenarios. Some orgs use them for regression of simple flows; Apex tests remain primary in CI.

---

### Q63. How do you version and deploy flows? [Intermediate]

- Each save creates a **version**; only one active version.
- Deploy via metadata (`flows/MyFlow.flow-meta.xml`); deploying an active flow to production — by default flows deploy as active or inactive based on settings ("Deploy processes and flows as active" in Process Automation Settings requires test coverage of flows when enabled).
- Keep flows in Git; review XML diffs in PRs (noisy but valuable), or use Flow comparison tools.
- Max 50 versions — delete old versions periodically.

---

## 10. Approval Processes & Flow Approvals

### Q64. What is an approval process? [Basic]

An automated process for approving records (discount > 20%, scholarship award). Components:
- **Entry criteria** (which records can enter).
- **Initial submitter** & initial submission actions (often **record lock**, field update Status=Pending).
- **Approval steps** (each with criteria, approver: user, queue, manager (hierarchy field), related user field; unanimous/first response for multiple approvers; delegated approvers).
- **Final approval / final rejection actions** (field updates, email alerts, tasks, outbound messages; unlock).
- **Recall actions**.

---

### Q65. Can approval processes be triggered automatically? [Intermediate]

Not by themselves — they need a submit action. Auto-submit options:
- Flow **Submit for Approval** action (record-triggered after-save).
- Apex: `Approval.ProcessSubmitRequest`.
```apex
Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
req.setObjectId(oppId);
req.setSubmitterId(UserInfo.getUserId());
req.setProcessDefinitionNameOrId('Discount_Approval');
req.setSkipEntryCriteria(false);
Approval.ProcessResult result = Approval.process(req);
```
- Approve/reject via `Approval.ProcessWorkitemRequest` (`setAction('Approve')`, `setWorkitemId`).

---

### Q66. What objects store approval data? [Advanced]

`ProcessInstance` (one per approval run), `ProcessInstanceStep` (history), `ProcessInstanceWorkitem` (pending approvals), `ProcessInstanceNode`, `ProcessDefinition`. Query pending approvals:
```apex
SELECT Id, ProcessInstance.TargetObjectId, ActorId
FROM ProcessInstanceWorkitem
WHERE ProcessInstance.Status = 'Pending'
```

---

### Q67. What are record locks in approvals? [Intermediate]

When a record is submitted, it's typically **locked**: only admins and the current approver (if allowed via "Administrators OR the currently assigned approver can edit records during the approval process") can edit. Apex can lock/unlock with `Approval.lock()` / `Approval.unlock()` (requires "Enable record locking and unlocking in Apex" in Process Automation Settings).

---

### Q68. What are Flow Approval Processes (Approval Orchestration)? [Advanced]

Salesforce introduced **flow-based approvals** built on **Flow Orchestration** (GA around Spring '25): you build an *Autolaunched Approval Orchestration* or *Record-Triggered Approval Orchestration* with **approval steps** (assigned to users/groups/queues), background steps, parallel/serial stages, and a work item UI (Approvals Lightning components / Approval trace). Advantages: multi-stage parallel approvals, richer logic, Flow-based actions, better visibility. Classic approval processes still exist and are supported.

Interview stance: "For new complex approvals I'd evaluate Flow Approval Processes; for simple single-step approvals the classic approval process is still fine. I'd confirm licensing/entitlements for orchestration runs."

---

### Q69. Design: Scholarship > ₹1,00,000 needs Finance Head approval, then Dean; < ₹1L needs only Program Manager. [Intermediate]

Classic approval process on `Scholarship_Award__c`:
- Entry criteria: `Status = 'Draft'`.
- Initial actions: lock record, Status = Submitted.
- Step 1 (criteria `Amount__c < 100000`): approver = related user `Program_Manager__c`; else skip.
- Step 2 (criteria `Amount__c >= 100000`): Finance Head (queue/user), then Step 3: Dean.
- Final approval: Status = Approved, email alert to student; final rejection: Status = Rejected, unlock.
- Auto-submit via record-triggered flow when `Status` changes to Ready.
Alternatively, Flow Approval Orchestration with conditional stages.

---

### Q70. How can a user approve from mobile/email? [Basic]

Approvals appear in Salesforce mobile app and the Items to Approve component; **email approval response** (reply with "Approve"/"Reject") can be enabled in Process Automation Settings / approval settings.

---

### Q71. How do you report on approval history? [Intermediate]

Use the **Approval History** related list on the record and standard approval-related reporting where available; for richer analytics, query the `ProcessInstance*` objects (SOQL) and surface them in an LWC, or copy key milestones (submitted/approved dates, approver) into fields on the record via approval actions so they're reportable.

---

## 11. Other Automation Tools

### Q72. Which non-Flow automation tools still matter? [Basic]

| Tool | Status / Use |
|---|---|
| Assignment Rules | Lead & Case — one active rule per object; run on create (and on edit via API header / "Assign using active assignment rule" checkbox; Apex `Database.DMLOptions.assignmentRuleHeader`) |
| Auto-Response Rules | Lead & Case auto emails (web-to-lead/case, email-to-case) |
| Escalation Rules | Case escalation by age |
| Entitlement Processes / Milestones | Service SLAs |
| Duplicate/Matching Rules | Prevent duplicates (see file 04) |
| Validation Rules | Data quality |
| Approval Processes | Still supported |
| Workflow Rules / Process Builder | **End of support (Dec 31, 2025)** – migrate |
| Apex triggers | Full control |
| Platform Events / CDC | Event-driven |
| Einstein / Agentforce actions | Agents invoke flows/Apex as actions |

---

### Q73. How do you run assignment rules from Apex? [Intermediate]

```apex
Database.DMLOptions dmo = new Database.DMLOptions();
dmo.assignmentRuleHeader.useDefaultRule = true;
Case c = new Case(Subject='Fee query');
c.setOptions(dmo);
insert c;
```
Flows can't directly toggle the assignment rule header on Create Records — use invocable Apex for that, or use Omni-Channel/flow-based routing.

---

### Q74. How do Agentforce actions relate to Flow? [Intermediate]

Agentforce agents use **actions** that can be **autolaunched flows**, **invocable Apex**, **prompt templates**, or standard actions. The flow's API name, label, descriptions and input/output variable descriptions are used by the reasoning engine to choose and fill the action — so write **clear descriptions**. Flows used as agent actions run in the context configured for the agent user. This links your Agentforce practice experience to Flow skills.

---

### Q75. What are Custom Notifications and how are they sent? [Basic]

Custom Notification Types (Setup) delivered to desktop bell and mobile push. Send via Flow **Send Custom Notification** action or Apex `Messaging.CustomNotification` (`setNotificationTypeId`, `setTargetId`, `send(Set<String> recipients)`).

---

### Q76. What's the difference between Process Automation Settings and Flow settings you'd configure? [Intermediate]

Process Automation Settings: default workflow user, flow error email recipients, approval record locking in Apex, debug flows as other users, deploy processes/flows as active, email approval response, etc.

---

### Quick Revision

| Topic | Remember |
|---|---|
| Before-save | Same-record updates, no DML, no actions, fastest |
| After-save | Related records, actions, async/scheduled paths |
| `$Record__Prior` | Old values |
| WFR/PB | No new creation; End of Support 31-Dec-2025; still run unsupported → migrate |
| Migrate to Flow tool | Setup; review unsupported items & pending time-based actions |
| Invocable | One per class, static, List in → List out (same order) |
| Flow from Apex | `Flow.Interview.createInterview(name, map).start()` — autolaunched only |
| Screen flow | Transaction boundary at each screen |
| Order | before-save flow → before trigger → validation → dup rules → after trigger → (WFR/PB) → after-save flow → rollups → sharing → commit |
| Fault paths | On every DML/action; log via platform event "publish immediately" |
| Approvals | Classic still supported; Flow Approval Orchestration for complex |
