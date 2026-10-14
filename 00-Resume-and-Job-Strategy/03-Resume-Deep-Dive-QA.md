# Resume Deep-Dive Q&A — "Tell me about your project"

> Interviewers at the 3+ year level spend **30–50% of the interview on your own resume**. This file prepares you for that.
> The answers are **templates written in first person**. Replace every `[bracket]` with your real details. Never claim something you didn't do, because follow-up questions will expose it.
> The topic folders contain more project-specific deep dives:
> `03-Integration/06-Scenario-Questions.md` (Zoho), `04-Data-Cloud/06-Scenario-Questions.md` (multi-org), `05-Agentforce/06-Scenario-Questions.md` (WhatsApp agent + orchestrator).

## Contents
1. Opening pitch
2. Data Cloud multi-org project
3. Apex batch / performance bullet
4. Security bullet
5. Testing bullet
6. LWC bullet
7. Agentforce bullets
8. Zoho integration
9. BRD-Jira orchestrator
10. Research internship
11. Leadership / career questions
12. Questions to ask the interviewer

---

## 1. Opening Pitch

### Q1. "Tell me about yourself / walk me through your resume." (60–90 seconds)
**Template:**
> "I'm Siddartha, a Salesforce Developer at Myridius, where I've worked since July 2024 after graduating from DTU. My work has three main threads.
> **First, Data Cloud:** on an Education Cloud program I designed and built a multi-org sync through Data Cloud — two orgs, 15+ objects, with transforms, Data Actions and Data Cloud-triggered Flows that preserve parent-child and lookup relationships. On the Apex side I wrote batch and queueable jobs that process 500K+ records nightly, and I cut the runtime by 40%.
> **Second, Agentforce:** I led our Agentforce practice. I trained 10+ interns and ran 6+ POCs. One of them became a production agent for an FMCG client's dealer network on WhatsApp, which cut manual case creation by about half.
> **Third, integration:** I built a bidirectional Zoho Books–Salesforce integration using Named Credentials, Apex REST and Zoho Flows.
> I'm certified in Data Cloud and Agentforce, and I was recognised as Exceptional Fresher 2024–25. I'm now looking for a developer role where I can own larger technical designs — [tie this to the company: e.g. 'your Agentforce practice is growing fast']."

**Tips:** Keep it under 90 seconds. End on a hook that steers them toward your strongest project. Don't recite your school marks.

### Q2. "Which project are you most proud of, and why?"
Pick **Data Cloud multi-org**, because it has the most technical depth. Use this structure: problem → your design decision → hardest issue → result → what you'd do differently.

---

## 2. Data Cloud Multi-Org Project

### Q3. What was the business problem?
> "The client ran [two orgs — e.g. one for admissions/marketing and one for student services] after [a merger / separate business units]. Leadership needed a single view of the [student/learner] across both, and records created in one org had to appear in the other with their relationships intact."

### Q4. Why Data Cloud instead of Salesforce-to-Salesforce, MuleSoft, Salesforce Connect, or custom Apex callouts?
Good points to make (use the ones that were true for you):
- **Salesforce-to-Salesforce** is legacy and limited. It is not recommended for new builds.
- **Salesforce Connect** gives virtual, read-oriented access, not physical copies. Cross-org adapter limits and callouts happen on every view.
- **Custom Apex callouts both ways** would need loop prevention, retry handling and ID mapping, and every object adds more code to maintain.
- **MuleSoft** would mean extra licence cost and another team.
- **Data Cloud** was [already licensed / strategic]. It gives harmonisation into the Customer 360 model, identity resolution across the two orgs, and native activation back into CRM through Data Actions and Data Cloud-triggered Flows.
- Mention the trade-off honestly: **latency** (near-real-time, not transactional) and **credit consumption**.

### Q5. Walk me through the data flow end to end.
```
Org A (CRM connector) ─► Data Stream ─► DLO ─► (Data Transform) ─► DMO ─► Identity Resolution ─► Unified Profile
                                                                    │
                                              Data Action / Data Cloud-Triggered Flow
                                                                    ▼
                                                        Org B (upsert via Flow/Apex)
```
Explain each layer in one line. Explain **why you needed transforms** (for example, to standardise picklists, derive keys, or join parent and child).

### Q6. How did you preserve parent-child / lookup relationships across orgs?
Points to cover (use the ones you actually did):
- **External ID on each target object** that stores the source record ID (and the source org identifier), then **upsert** keyed on it.
- Resolve lookups by **External ID reference** (setting the parent via its External ID in the sObject relationship) instead of querying for target IDs.
- **Ordering:** load parents before children, or handle the case where a child arrives before its parent. Options: retry queue, placeholder parent, or a deferred Queueable re-process.
- **Key qualifiers / source prefixes** so IDs from org A and org B don't collide in the DMO.

### Q7. What happens if the child record arrives before the parent?
> "[Describe your real approach — e.g. the Flow or Apex catches the missing-parent case, writes it to a staging/error object with status 'Pending Parent', and a scheduled Queueable retries those records every N minutes. After X retries it alerts the support queue.]"

### Q8. How did you handle deletes?
Common answers: soft-delete flag synced as a field, CDC/deleted-record capture, or a periodic reconciliation batch. Say which one you used and why.

### Q9. How did you avoid infinite update loops between the two orgs?
- An "origin org" field, plus skipping records whose last change came from the integration user.
- Only syncing on changes to relevant fields.
- Trigger/Flow bypass driven by a Custom Permission assigned to the integration user.

### Q10. How did you test and monitor it?
Data Stream refresh history, Data Action and Flow error logs, a custom integration log object, reconciliation reports (record counts per object in both orgs), and alert emails/Slack messages.

### Q11. What would you do differently?
Show maturity: *"Design the error/retry framework on day one instead of adding it later"*, *"Plan Data Cloud credit consumption earlier"*, *"Document the key strategy as an ADR"*, *"Use Data Kits for deployment from the start."*

---

## 3. Apex Batch / Performance Bullet

### Q12. Describe the nightly job that processes 500K+ records.
Prepare: object, trigger (Scheduled → Batch → chained Queueable?), **batch scope size and why**, Database.Stateful use, how failures are captured (Database.SaveResult with allOrNone=false, then log), and how you chain to the next job in `finish()`.

### Q13. "You cut runtime by 40% — how exactly?"
Typical real levers (use the ones you actually pulled):
- Made the SOQL in `start()` **selective**: filters on indexed fields such as LastModifiedDate, an External ID, or a custom index you requested.
- Removed SOQL/DML from loops and used Maps for lookups.
- Tuned the **scope size**: larger for simple logic, smaller when triggers on the target object are heavy.
- Moved non-essential logic out of triggers that the batch DML fired, using a bypass.
- Split one monolithic batch into parallel jobs per object or per segment.
- Avoided row-lock contention by sorting or grouping records by parent ID.
State the numbers: *"from about [5h] to about [3h]"*.

### Q14. Why Batch here instead of Queueable?
Batch: up to 50M records through a QueryLocator, a fresh set of governor limits per chunk, and built-in chunking. Queueable: better for small or medium chained work, callouts, and passing complex state.

### Q15. What if the batch fails halfway?
Successful chunks stay committed, because each `execute` is its own transaction. Track failures (Stateful counters, or an error log object), make the job **idempotent** (upsert by External ID) so re-running is safe, and use `AsyncApexJob` for monitoring. Batch Apex error events (`BatchApexErrorEvent` with `Database.RaisesPlatformEvents`) are an option.

---

## 4. Security Bullet

### Q16. How did you enforce FLS and CRUD in 20+ controllers?
- `with sharing` for record-level access.
- For reads: `WITH USER_MODE` in SOQL (modern), or `Security.stripInaccessible(AccessType.READABLE, records)`.
- For DML: `Database.insert(records, AccessLevel.USER_MODE)` or `stripInaccessible(AccessType.CREATABLE/UPDATABLE)`.
- Older code may use `Schema.sObjectType.X.isAccessible()` / `fields.Y.isUpdateable()`.
- Explain **why** you chose one approach: USER_MODE throws on the first violation and reports all of them; stripInaccessible silently removes the fields, which suits UI read paths.

### Q17. Then why do integration batch classes often run `without sharing`?
System-level sync jobs need to see all data. Keep that code in a separate, clearly named class, and keep user-facing controllers `with sharing`. (Classes declared `inherited sharing` take the caller's mode.)

---

## 5. Testing Bullet

### Q18. How did you reach 90% coverage? Wasn't that just coverage-chasing?
> "Coverage was a side effect. Each test asserts behaviour: positive, negative, bulk (200+ records) and permission (`System.runAs`) cases. Callouts use `HttpCalloutMock` implementations with separate success, 4xx/5xx and timeout responses. A `TestDataFactory` keeps setup consistent, and `Test.startTest/stopTest` gives fresh limits and forces async jobs to finish so I can assert their results."

### Q19. How do you test a batch that does a callout?
Implement `Database.AllowsCallouts`, set `Test.setMock` before `Test.startTest()`, run `Database.executeBatch(job, 200)` inside start/stop (only one `execute` runs in a test), then assert on the records and logs.

---

## 6. LWC Bullet

### Q20. What does "metadata-driven LWC" mean in your project?
> "Instead of hardcoding fields and columns, the component reads its configuration — [object, field list, column labels, filters] — from [Custom Metadata Types / field sets / an @api property set in Lightning App Builder]. An Apex controller returns the config plus the data, so admins can reuse the same component on different objects without code changes."

Follow-ups to prepare: how you fetch metadata (`@AuraEnabled(cacheable=true)`), how you enforce FLS on dynamic fields, how you refresh after an edit (`refreshApex`, `notifyRecordUpdateAvailable`), and how you rendered charts (Chart.js via `loadScript` from a static resource?).

### Q21. What does "real-time data handling" mean here?
Be specific: Platform Events or CDC via `lightning/empApi`, polling, or LDS cache refresh. If it was only "refresh on save", say so plainly.

---

## 7. Agentforce Bullets

### Q22. Walk me through the WhatsApp dealer agent.
Channel (Enhanced Messaging for WhatsApp → Messaging session → Agentforce Service Agent), topics (e.g. order status, scheme/offer info, complaint), actions (Flow/Apex lookups of dealer orders, knowledge answers), prompt templates, escalation to a human through Omni-Channel, and how dealer identity was verified.

### Q23. How did you measure the 50% reduction in manual cases?
Case count from the dealer channel over [N weeks] before vs after go-live, normalised by inquiry volume. Mention what was excluded.

### Q24. What went wrong during the POCs, and how did you fix it?
Typical real issues: the agent picked the wrong topic (fixed by sharpening topic descriptions and scope and adding negative instructions), action inputs weren't populated (fixed with better `@InvocableVariable` descriptions), hallucinated answers (fixed by grounding on knowledge and adding a "say you don't know" instruction), and latency.

### Q25. How did you train 10+ interns?
Your curriculum, hands-on labs, review process, and one intern success story. This answers "can you be a senior / mentor?"

---

## 8. Zoho Integration

### Q26. Explain the architecture.
- **Salesforce → Zoho:** [trigger/Flow → Queueable callout using a Named Credential with OAuth 2.0 → Zoho Books REST API].
- **Zoho → Salesforce:** [Zoho Flow + Deluge script → Salesforce Apex REST endpoint (`@RestResource`) authenticated through a Connected App].
- **Mapping and errors:** Deluge maps the payloads; Salesforce logs failures to [an Integration_Log__c object] and retries.
- **Loop prevention:** [an External ID on both sides + a "last modified by integration" check].

### Q27. Why Apex REST instead of the standard REST API for inbound?
A custom endpoint lets you validate input, transform it, and upsert several objects in one transaction with a business-friendly contract, which reduces Deluge complexity. The standard API is fine for simple single-object CRUD.

### Q28. How is the OAuth token refreshed?
The Named Credential / External Credential handles the token lifecycle (refresh-token flow), so no token is stored in code.

---

## 9. BRD-Jira Multi-Agent Orchestrator

### Q29. What are the 4 stages?
Prepare a crisp version: e.g. **(1) Ingest/parse** BRD + TDD → **(2) Retrieve** Jira tickets (via [Jira API/MCP]) and Salesforce metadata (via [sf CLI]) → **(3) Gap analysis** agent maps requirements to tickets and metadata and flags what isn't covered → **(4) Generate** new Jira tickets and scaffold metadata (permission sets, FlexiPages, Flows, Apex).

### Q30. How did you stop the LLM from generating wrong metadata?
Human-in-the-loop review, deploying to a scratch org or sandbox first, validating with `sf project deploy validate`, templates and schemas for metadata, and keeping the scope narrow.

### Q31. Which model or framework? Cost? Accuracy?
Know your real answers: model, how you measured gap-detection accuracy (precision on a sample of tickets), and the time saved.

---

## 10. Research Internship

### Q32. Briefly explain your research.
One sentence each: palm print (Gabor + fuzzy BTC features), iris (CNN to find the ROI, ResNet for classification), score-level fusion, hybrid JSO–CSO metaheuristic for feature selection → 97.6%. **Then bridge back:** *"It taught me to evaluate systems with metrics, which I now apply to agent evaluation in Agentforce."*

---

## 11. Leadership / Career

### Q33. Why are you leaving Myridius after about 2 years?
Stay positive: *"I've had great exposure to Data Cloud and Agentforce. I'm looking for [larger scale / product ownership / deeper architecture responsibility] that [Company] offers."* Never criticise your employer.

### Q34. You have 2.3 years, but this role asks for 3+. Why should we consider you?
See `02-Target-Roles-and-Job-Search.md` §4.

### Q35. Where do you see yourself in 3 years?
*"As a technical lead or architect in Data Cloud and AI on Salesforce. I'm working toward PD2 and [Application/Data Architect] credentials."*

### Q36. What is your biggest technical weakness?
Name something real that you are working on: *"My MuleSoft and enterprise middleware experience is limited. I'm doing [course/Trailhead] and used the patterns in my Zoho work."*

---

## 12. Questions to Ask the Interviewer
1. What does the Salesforce roadmap look like for the next year? Are Agentforce and Data Cloud on it?
2. How is the team structured: developers, admins, architects, QA? Who does code review?
3. What does your deployment pipeline look like (DevOps Center, Copado, Gearset, GitHub Actions)?
4. What would success look like for this role in the first 90 days?
5. What is the biggest technical challenge the team faces right now?
