# Accenture Data 360 Interview: 7-Day Plan

> **Role:** Data 360 (Salesforce Data Cloud), about 3 years of experience, Accenture
> **Plan written:** Wed 2 Dec 2026. **Interview date:** ____________ (fill in, and shift the day dates below if it isn't Wed 9 Dec)
> **Time needed:** 4–5 hours a day
> **How to use:** Tick the boxes as you go. Each day ends with a **self-test**. If you can't do the self-test from memory, repeat that part the next morning before starting new material.

---

## Contents
1. Do today (before studying)
2. Your positioning
3. Daily routine
4. Day-by-day plan
5. Calculated Insight SQL practice
6. Consulting and client-facing questions
7. Numbers Defense sheet (fill in)
8. Check against the latest release
9. Questions to ask the interviewer
10. Day before and day of
11. Progress tracker

---

## 1. Do Today (before studying)

- [ ] **Revoke the Gemini API key.** `mammothneck/LLM-Agent` is public and contains `Autogen/.env` with a `GEMINI_API_KEY`. Regenerate the key in Google AI Studio or Google Cloud Console first. Deleting the file afterwards is not enough on its own, because the key stays in the git history.
- [ ] Delete `Autogen/.env` from the repo and add `.env` to `.gitignore`.
- [ ] **Decide on GitHub (max 1 hour).** Choose one:
  - Clean up `LLM-Agent`: remove the `.sfdx/` folder (4,700+ standard-library stub files that make GitHub label it "Apex"), write a 10-line README (what the agents do, which framework and model, how to run it) and pin it.
  - Or remove the GitHub link from your resume for now.
- [ ] Decide how you'll answer if someone asks "Is `LLM-Agent` the BRD-Jira orchestrator on your resume?" Answer: ____________
- [ ] **Ask your recruiter:** How many rounds are there? Is there live coding or an online test? Is it a Data 360 developer, consultant or architect track? Which client or industry is it for?
- [ ] Get the job description and highlight every skill in it. Anything highlighted that isn't in this plan goes into Day 6.

---

## 2. Your Positioning

**One line:** *"A Salesforce developer with about 2.5 years of delivery who has built a production multi-org Data Cloud (Data 360) sync and production Agentforce agents, and holds both certifications."*

**Experience question ("we asked for 3"):** You started in July 2024, so you have about 2 years 5 months. Never round up, because background checks verify dates. Use the answer in [02-Target-Roles-and-Job-Search.md §4](02-Target-Roles-and-Job-Search.md) and [06-Admin/09 Q16](../06-Admin/09-Behavioral-and-HR.md).

**What Accenture will look for:** Accenture is a consulting firm (an SI). Besides technical depth, they check whether you can face a client: gather requirements, explain trade-offs to non-technical people, estimate effort and cost, and work with onshore/offshore teams. Section 6 covers this.

---

## 3. Daily Routine

| When | What | Time |
|---|---|---|
| Morning | 20 questions from [04-Data-Cloud/07-Rapid-Fire-QA.md](../04-Data-Cloud/07-Rapid-Fire-QA.md), answered out loud **before** reading the answer. Mark the ones you missed. | 30 min |
| Main block | That day's topic (below) | 3 h |
| Evening | 1 thing written by hand: a SQL query, a trigger, or an architecture diagram | 45 min |
| Before bed | Re-answer the questions you missed that morning | 15 min |

Answer out loud. Reading an answer and understanding it is not the same as being able to say it under pressure.

---

## 4. Day-by-Day Plan

### Day 1 — Wed 2 Dec: Your story
Interviews at this level spend 30–50% of the time on your own project. This day matters most.

- [ ] Do Section 1 (security fix, GitHub, recruiter questions).
- [ ] Fill in **every** row of the Numbers Defense sheet (Section 7).
- [ ] Replace every `[bracket]` in [03-Resume-Deep-Dive-QA.md](03-Resume-Deep-Dive-QA.md) §1, §2 and §7 with your real details.
- [ ] Practise the 90-second "tell me about yourself" pitch out loud 5 times. Time it.
- [ ] Draw the multi-org architecture on paper from memory: Org A → Data Stream → DLO → Transform → DMO → Identity Resolution → Data Action / Data Cloud-triggered Flow → Org B.
- [ ] Read [04-Data-Cloud/06-Scenario-Questions.md](../04-Data-Cloud/06-Scenario-Questions.md) Q21–Q32 (your project deep-dive).

**Self-test:** Explain the project for 5 minutes without notes, including why you chose Data Cloud over Salesforce Connect, Salesforce-to-Salesforce and MuleSoft, how you kept parent-child relationships, and what happens when a child arrives before its parent.

---

### Day 2 — Thu 3 Dec: Data 360 foundations and data modeling

- [ ] [04-Data-Cloud/01-Data-Cloud-Fundamentals.md](../04-Data-Cloud/01-Data-Cloud-Fundamentals.md): naming note, then Sections A–J (Q1–Q72). Focus on: architecture, data streams, connectors, **Zero Copy**, **data spaces**, **credits**, **Data Kits**.
- [ ] [04-Data-Cloud/02-Data-Modeling-DLO-DMO.md](../04-Data-Cloud/02-Data-Modeling-DLO-DMO.md): Sections A–H (Q1–Q66). Focus on: DSO vs DLO vs DMO, categories (Profile / Engagement / Other), primary keys, the **Individual / Contact Point** model, multi-org modeling.
- [ ] Skim Section I (Education Cloud) only because it was your project's industry.

**Self-test:**
1. Explain DSO → DLO → DMO and why there are three layers.
2. What are the three data categories, and why does Engagement need an event date field?
3. Explain Zero Copy in two sentences, with one example of when you would and wouldn't use it.
4. What is a data space, and when would a client need more than one?
5. Which actions consume the most credits, and how would you reduce them?

---

### Day 3 — Fri 4 Dec: Identity resolution, transforms, insights, segments

- [ ] [04-Data-Cloud/03-Identity-Resolution-and-Unification.md](../04-Data-Cloud/03-Identity-Resolution-and-Unification.md): all sections (Q1–Q62). Focus on: match rules vs reconciliation rules, exact vs fuzzy matching, unified objects, link objects, key rings, troubleshooting (Section H).
- [ ] [04-Data-Cloud/04-Transforms-Insights-Segments.md](../04-Data-Cloud/04-Transforms-Insights-Segments.md) Sections A–E (Q1–Q51): batch vs streaming transforms, calculated vs streaming insights, segmentation, activation.
- [ ] Evening: write the Section 5 SQL problems **by hand**, then compare with the answers.

**Self-test:**
1. A customer appears twice in unified profiles. Name 3 possible causes.
2. Match rule vs reconciliation rule: what does each decide?
3. Batch vs streaming data transform: when do you use each?
4. Calculated Insight vs Streaming Insight vs formula field: when do you use each?
5. A segment count looks wrong. How do you investigate?

---

### Day 4 — Sat 5 Dec: Getting data out, developer topics, Agentforce grounding

- [ ] [04-Data-Cloud/05-Actions-Flows-and-Developer-Topics.md](../04-Data-Cloud/05-Actions-Flows-and-Developer-Topics.md): all sections (Q1–Q40). Focus on: **Data Actions** and targets, **Data Cloud-triggered Flows**, surfacing data in CRM, **Apex access** (`ConnectApi.CdpQuery`), **Query API**, **Ingestion API** (streaming vs bulk), permissions, Data Kits, monitoring.
- [ ] [04-Data-Cloud/04-Transforms-Insights-Segments.md](../04-Data-Cloud/04-Transforms-Insights-Segments.md) Sections F–H (Q52–Q70): Query API and SQL, Data Graphs, unstructured data and vector search.
- [ ] [05-Agentforce/04-Knowledge-RAG-and-Data-Cloud.md](../05-Agentforce/04-Knowledge-RAG-and-Data-Cloud.md) Parts A and C: RAG, search indexes, chunking, retrievers.
- [ ] Skim [05-Agentforce/01-Agentforce-Fundamentals.md](../05-Agentforce/01-Agentforce-Fundamentals.md). Data 360 roles now usually include "Data 360 as the grounding layer for Agentforce".

**Self-test:**
1. Data Action vs Data Cloud-triggered Flow vs Platform Event: how do you choose?
2. An external system must send 1 million rows nightly plus real-time events. Which Ingestion API modes do you use, and how is it authenticated?
3. How do you read Data 360 data from Apex? From an LWC on a record page?
4. What is a Data Graph and why does it help an agent's response time?
5. Walk through how an Agentforce agent answers from a PDF stored in Data 360.

---

### Day 5 — Sun 6 Dec: Core Salesforce (still asked in Data roles)
If you fall behind, cut this day first. Keep only the rapid-fire files.

- [ ] [01-Apex/10-Rapid-Fire-QA.md](../01-Apex/10-Rapid-Fire-QA.md): all.
- [ ] Write these by hand from [01-Apex/11-Coding-Interview-Bank-Triggers-Batch-Async.md](../01-Apex/11-Coding-Interview-Bank-Triggers-Batch-Async.md):
  - [ ] Q13 Rollup count of Contacts on Account (trigger, bulkified)
  - [ ] Q16 One trigger per object plus a handler
  - [ ] Q36 Processing 500K+ records with a selective, incremental batch query (this matches your resume)
  - [ ] Q41 Callout Queueable with a Named Credential
- [ ] [06-Admin/03-Flows-and-Automation.md](../06-Admin/03-Flows-and-Automation.md) Q1–Q8, Q18–Q24 (Flow types, Flow vs Apex, bulk behaviour).
- [ ] [03-Integration/07-Rapid-Fire-QA.md](../03-Integration/07-Rapid-Fire-QA.md): all.
- [ ] Sharing model refresher: OWD, role hierarchy, sharing rules, permission sets, `with sharing` / `USER_MODE`.

**Self-test:** Write a bulk-safe trigger in under 10 minutes without an IDE. Explain the governor limits you protected against.

---

### Day 6 — Mon 7 Dec: Scenarios, consulting, behavioural

- [ ] Answer **all 32** questions in [04-Data-Cloud/06-Scenario-Questions.md](../04-Data-Cloud/06-Scenario-Questions.md) out loud. Use: understand the requirement → options → choice and trade-off → risks → how you'd validate.
- [ ] [05-Agentforce/06-Scenario-Questions.md](../05-Agentforce/06-Scenario-Questions.md) Q1–Q20.
- [ ] Section 6 of this file (consulting questions) out loud.
- [ ] [06-Admin/09-Behavioral-and-HR.md](../06-Admin/09-Behavioral-and-HR.md): prepare STAR stories for Q3–Q10.
- [ ] Section 8 (check the latest release).
- [ ] Anything highlighted in the job description that this plan doesn't cover.

**Self-test:** For 5 random scenario questions, give a structured 2-minute answer that ends with a trade-off.

---

### Day 7 — Tue 8 Dec: Mock interview and review (no new topics)

- [ ] Do a 60-minute mock interview (friend, colleague or recorded). Use this order: intro → project deep-dive → 10 Data 360 questions → 2 scenarios → 1 coding/SQL → behavioural → your questions.
- [ ] Watch or listen back. Note any filler, rambling or answer longer than 2 minutes.
- [ ] Re-do every question you marked as missed this week.
- [ ] [04-Data-Cloud/07-Rapid-Fire-QA.md](../04-Data-Cloud/07-Rapid-Fire-QA.md) and [05-Agentforce/07-Rapid-Fire-QA.md](../05-Agentforce/07-Rapid-Fire-QA.md), fast pass.
- [ ] Prepare your questions for the interviewer (Section 9).
- [ ] Do Section 10 (day before).

---

### Skip this week
Aura / Visualforce, deep LWC, JavaScript puzzles. Skip OmniStudio unless the job description mentions Industries, Health or Life Sciences clouds.

---

## 5. Calculated Insight SQL Practice

The repo has only a few SQL examples, and you may be asked to write a Calculated Insight (CI). Write each answer by hand before reading it.

> **Field and object names here are illustrative.** In a real org, check the API names in Data Cloud's Data Model tab. The unified-object suffix (`XXXX` below) depends on the identity resolution ruleset.

**Rules to remember (verify in current docs):**
- Measures are aggregates (`SUM`, `COUNT`, `AVG`, `MIN`, `MAX`). Dimensions are the non-aggregated fields in `GROUP BY`.
- Every column needs an alias ending in `__c`.
- To use a CI in segmentation, include a profile key (Individual ID or Unified Individual ID) as a dimension.
- Use the **Unified** Individual ID when the business means "one person across all sources".

### P1. Lifetime spend per unified customer 🟢
Sum completed order amounts for each unified individual.

<details><summary>Answer</summary>

```sql
SELECT
    ui.ssot__Id__c              AS unified_individual_id__c,
    SUM(o.Total_Amount__c)      AS lifetime_spend__c
FROM Sales_Order__dlm o
JOIN ssot__Individual__dlm i
    ON o.Customer_Id__c = i.ssot__Id__c
JOIN UnifiedLinkssotIndividualXXXX__dlm l
    ON i.ssot__Id__c = l.SourceRecordId__c
JOIN UnifiedssotIndividualXXXX__dlm ui
    ON l.UnifiedRecordId__c = ui.ssot__Id__c
WHERE o.Status__c = 'COMPLETED'
GROUP BY ui.ssot__Id__c
```
**Talking point:** The link object maps each source Individual to its unified profile. Without it you'd get one row per source record, so the same person in Org A and Org B would be counted twice.
</details>

### P2. Orders in the last 90 days 🟢

<details><summary>Answer</summary>

```sql
SELECT
    o.Customer_Id__c            AS individual_id__c,
    COUNT(o.Id__c)              AS orders_90d__c
FROM Sales_Order__dlm o
WHERE o.Order_Date__c >= CURRENT_DATE - INTERVAL '90' DAY
GROUP BY o.Customer_Id__c
```
**Follow-up:** "Why is this number different tomorrow even with no new orders?" Because the 90-day window moves. CIs recalculate on a schedule, so the value is only as fresh as the last run.
</details>

### P3. Average order value per customer per channel 🟡
Channel (`Web`, `Store`, `App`) should be a dimension.

<details><summary>Answer</summary>

```sql
SELECT
    o.Customer_Id__c                        AS individual_id__c,
    o.Channel__c                            AS channel__c,
    SUM(o.Total_Amount__c) / COUNT(o.Id__c) AS avg_order_value__c,
    COUNT(o.Id__c)                          AS order_count__c
FROM Sales_Order__dlm o
WHERE o.Status__c = 'COMPLETED'
GROUP BY o.Customer_Id__c, o.Channel__c
```
**Talking point:** `AVG(...)` also works. Computing it from `SUM / COUNT` makes the logic explicit and lets you expose `order_count__c` as a second measure.
</details>

### P4. Email opens in the last 30 days (Engagement data) 🟡
The answer is Q19 in [04-Data-Cloud/04-Transforms-Insights-Segments.md](../04-Data-Cloud/04-Transforms-Insights-Segments.md). Write it yourself first.

**Follow-up:** "Why does the Engagement category matter here?" Engagement DMOs are time-based events and need an event date field. That date field is what the 30-day filter uses.

### P5. Trap question: "Add a Gold / Silver / Bronze tier column to P1" 🔴

<details><summary>Answer</summary>

A tier label is text derived from an aggregate. It is neither a numeric measure nor a raw dimension, so putting it in the CI is the wrong place (verify current CI rules). Better design:
- Keep `lifetime_spend__c` as the measure in the CI.
- Define the tiers in **segment filters** (`lifetime_spend__c >= 50000` → Gold), or
- If the tier must be stored and reused, compute it in a **batch data transform** that writes to a DMO field.

**Why this is a good interview answer:** It shows you know where logic belongs. The business can change the tier thresholds in segmentation without editing SQL.
</details>

### P6. Data quality check: orphan child records 🟡
Count Course Enrollments whose student doesn't exist in the Individual DMO. The answer is Q26 in [04-Data-Cloud/04-Transforms-Insights-Segments.md](../04-Data-Cloud/04-Transforms-Insights-Segments.md).

**Follow-up:** "How would you use this in production?" Run it after every load. If the count goes above zero, alert support. This connects to "child arrives before parent" in your project.

### Streaming Insight (just know the shape)
Streaming Insights use a time window, e.g. `GROUP BY WINDOW(event_time, '10 MINUTE'), individual_id`. See Q30 in the same file. Use case: "a customer viewed the financial-aid page 3 times in 10 minutes → trigger a Data Action".

---

## 6. Consulting and Client-Facing Questions

Accenture interviewers often ask these. Structure each answer: **clarify → options → recommendation with trade-off → risk and mitigation**.

| # | Question | Points to cover |
|---|---|---|
| C1 | How do you run discovery for a Data 360 implementation? | Business use cases first (what will be activated, and where), then source systems inventory, data volumes and refresh needs, identifiers available per source, consent and PII rules, success metrics. Output: use-case backlog, source-to-DMO mapping sheet, identity strategy. |
| C2 | The client says "everything must be real-time". | Ask which use cases truly need seconds vs hours. Explain that real-time paths (streaming ingestion, streaming insights, Data Graphs) cost more credits. Propose real-time only for 1–2 high-value use cases and batch for the rest. |
| C3 | How would you estimate credit consumption? | Main drivers: rows ingested, transforms, identity resolution runs, CI runs, segment publishes, activations, queries. Size each with volume × frequency using Salesforce's rate card (verify current rates), then add a buffer and set up monitoring with Digital Wallet (verify name). |
| C4 | Explain identity resolution to a marketing manager. | "The same customer exists in several systems with slightly different details. We set rules, like same email or same phone plus name, to link them into one profile, so you don't email the same person twice and you see their full history." |
| C5 | Source data quality is poor (bad emails, missing IDs). | Profile the data first. Fix at source where possible. Clean in a data transform (normalise email and phone). Prefer exact matching on strong keys, use fuzzy matching carefully, and agree acceptable match rates with the client. |
| C6 | The client disagrees with your match rules (over-merging vs under-merging). | Show the trade-off with sample data: over-merging can send one person's data to another (privacy risk); under-merging gives duplicates (cost and poor experience). Recommend starting conservative and loosening rules with evidence. |
| C7 | How do you handle consent and PII? | Consent DMOs (Contact Point Consent), honour opt-outs in segment filters and at activation, data spaces to separate brands/regions, field-level access through permission sets, mask or don't ingest fields you don't need. |
| C8 | Why Data 360 and not the client's existing data warehouse (Snowflake / Databricks)? | They complement each other. Zero Copy lets Data 360 read the warehouse without copying data. Data 360 adds identity resolution, the Customer 360 model and native activation into Salesforce and Agentforce. Keep heavy analytics in the warehouse. |
| C9 | How do you work with an onshore team across time zones? | Clear written handoffs (status, blockers, next steps), overlap-hour calls, decisions recorded in the tracker, demos at the end of each sprint. Give a real example from Myridius. |
| C10 | A client asks for a feature outside the agreed scope. | Acknowledge it, estimate the impact, raise it through change control with the project manager, and don't silently absorb it. |
| C11 | How do you deploy Data 360 configuration across sandboxes and production? | Data Kits packaged with the CRM metadata, a deployment order (streams → mappings → identity rules → CIs → segments → activations), validation in a full or partial sandbox. See [04-Data-Cloud/05](../04-Data-Cloud/05-Actions-Flows-and-Developer-Topics.md) Section H. |
| C12 | Go-live is next week and unified profile counts look wrong. | Check stream refresh history, mapping errors, identity resolution run status and match rule results on sample records. Communicate early with a clear status and options. Don't guess the root cause in front of the client. |

---

## 7. Numbers Defense Sheet (fill in on Day 1)

Every number on your resume will be challenged. Write the real answer, not a template answer. (Same table as [01-Resume-Review.md §4](01-Resume-Review.md).)

| Claim | Likely question | My real answer |
|---|---|---|
| 2 orgs, 15+ objects | Which objects? Which was hardest and why? | |
| 10+ pipelines | Walk me through one end-to-end. | |
| Transforms | Which transforms, batch or streaming, and why? | |
| Identity resolution | What match rules did you use? What match rate did you get? | |
| Relationships across orgs | How did you keep lookups? What if the child arrives first? | |
| Loops | How did you stop the two orgs updating each other forever? | |
| Latency | How long from a change in Org A to the record in Org B? | |
| Credits | Roughly how many credits did it use? What was the biggest cost? | |
| 500K+ records/night | Which object? Batch size? How long does it take? | |
| 40% faster | From what to what? What change gave the gain? | |
| 20+ controllers | How did you enforce FLS: describe calls, `stripInaccessible` or `USER_MODE`? | |
| 90% coverage | How did you test the batch and the callouts? | |
| 10+ interns, 6+ POCs | Which POC went to production? | |
| 20+ knowledge docs | How were they chunked and indexed? How do you keep them fresh? | |
| 50% fewer manual cases | What was the baseline? Over what period? | |
| 6 Zoho objects | Which ones? How did you prevent sync loops? | |
| 30+ Jira tickets | What were the 4 stages? Which LLM? | |

---

## 8. Check Against the Latest Release (Day 6)

The docs in this repo were written around October 2026. Data 360 changes every release.

- [ ] Skim the [Spring '26 Agentforce and Data 360 highlights on Trailhead](https://trailhead.salesforce.com/content/learn/modules/spring-26-release-highlights/see-whats-new-agentforce-data-360-agentforce-sales), plus the release-notes summary for any newer release.
- [ ] Check the current name of the Data Cloud Consultant certification (it may now say Data 360). Use the right name when you mention your cert.
- [ ] Check Setup labels: does your org's Setup still say "Data Cloud" or "Data 360"?
- [ ] Search the repo for "verify" in `04-Data-Cloud/` and check the 5 items most likely to come up (limits, credit rates, feature names).
- [ ] The repo doesn't cover **data clean rooms**. Read one short summary so you can say what they are if asked.
- [ ] Read the Accenture job description once more and match each requirement to one story or answer.

---

## 9. Questions to Ask the Interviewer

Pick 2–3. Ask about the work, not about salary, in technical rounds.

1. Which client or industry would this role support, and where is that program today (discovery, build, or live)?
2. What is the Data 360 use case: marketing activation, service, Agentforce grounding, or something else?
3. Which source systems feed Data 360 on the project, and is Zero Copy in use?
4. How is the team split between onshore and offshore, and who owns the data model decisions?
5. What would a strong first 90 days look like in this role?
6. Does the team support certification paths, for example Data 360 or Agentforce architect tracks?

---

## 10. Day Before and Day Of

**Day before**
- [ ] No new topics after 6 pm.
- [ ] Re-read the Numbers Defense sheet and your pitch once.
- [ ] Test camera, mic, internet and screen sharing. Keep a notepad and pen ready to draw architecture.
- [ ] Have your resume PDF open, exactly the version Accenture has.
- [ ] Sleep at a normal time.

**During the interview**
- Clarify before answering a scenario: "Can I check one thing: is this batch or real-time?"
- If you don't know something, say what you do know and how you'd find out. Don't guess.
- Keep answers to about 2 minutes, then stop. Let them ask follow-ups.
- Offer to draw: "Can I sketch the data flow?"
- Use the interviewer's term (Data Cloud or Data 360).

---

## 11. Progress Tracker

| Day | Date | Topic | Done | Self-test passed | Weak spots to revisit |
|---|---|---|---|---|---|
| 1 | Wed 2 Dec | Your story | ☐ | ☐ | |
| 2 | Thu 3 Dec | Foundations and modeling | ☐ | ☐ | |
| 3 | Fri 4 Dec | Identity, transforms, insights, segments | ☐ | ☐ | |
| 4 | Sat 5 Dec | Data out, developer, Agentforce grounding | ☐ | ☐ | |
| 5 | Sun 6 Dec | Core Salesforce | ☐ | ☐ | |
| 6 | Mon 7 Dec | Scenarios, consulting, behavioural | ☐ | ☐ | |
| 7 | Tue 8 Dec | Mock interview and review | ☐ | ☐ | |

**If you fall behind:** Day 1 matters most, then Days 2–4, then Day 6. Cut Day 5 first.
