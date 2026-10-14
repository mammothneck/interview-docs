# Resume Review — Siddartha Aggarwal (Salesforce Developer)

> Reviewed against: Salesforce Developer / Senior Developer roles asking for 3+ years (India market, Oct 2026).
> Actual experience: Myridius, Jul 2024 – present (about 2 years 3 months), plus a research internship.

---

## 1. Overall Verdict

**What already works:** The resume is above average for 2 years of experience. You cover the three most in-demand skill areas of 2025–26: **Data Cloud (Data 360)**, **Agentforce** and **Integration**, and you hold both matching certifications. Your bullets include numbers (500K+ records, 40% faster, 50% fewer cases, 90% coverage) and real technical depth (Batch/Queueable, HttpCalloutMock, FLS/CRUD, Named Credentials). The "Exceptional Fresher" award and the mentoring point show ownership, which is what a 3+ year panel looks for.

**Biggest gaps for a *developer* role:**
1. **No Platform Developer I (PD1) certification.** Many developer job descriptions and partner firms filter on it. This is the single highest-return fix.
2. **Flow / declarative automation is missing from Skills.** Every developer interview asks Flow vs Apex.
3. **Space is spent on things that no longer matter** (Class X/XII scores, a 2-bullet biometric research section), while core developer signals are thin (Triggers, Platform Events, CI/CD, Experience Cloud).
4. **The Zoho bullet has no metric.**
5. **Missing ATS keywords:** "Data 360" (the new name for Data Cloud), "Flow Builder", "Platform Events", "REST/SOAP", "CI/CD", "Agentforce Builder"/"Agent Builder", "Prompt Templates".

---

## 2. Line-by-Line Feedback

### Header
| Item | Feedback |
|---|---|
| Location "New Delhi" but job is in Pune | Recruiters may wonder about it. Write `New Delhi, India · Open to Pune / Bengaluru / Hyderabad / Remote` (whatever is true). |
| LinkedIn / GitHub | Make sure the links really work in the PDF. Your GitHub should have at least one Salesforce repo (an LWC component library, a trigger framework, or a cleaned-up version of the BRD-Jira orchestrator). An empty GitHub link hurts more than having no link. |
| Add a Trailhead link | Optional, but useful for Salesforce roles (rank and badges). |

### Consider a 2-line Summary (optional, recommended for 3+ year targeting)
> Salesforce Developer (2+ yrs) with a Salesforce Data Cloud (Data 360) Consultant and Agentforce Specialist certification. Builds bulk-safe Apex, LWC and API integrations. Delivered a multi-org Data Cloud sync (15+ objects, 500K+ records/night) and production Agentforce agents on WhatsApp.

This frames you by **depth**, not by years. Do not write "3+ years". Let the impact do the work.

### Myridius — Data Cloud Multi-Org bullets
| Bullet | Feedback |
|---|---|
| "Architected and integrated two separate orgs…" | Good. Be ready to defend "Architected": were you the lead designer or a contributor? Interviewers will probe. If you weren't the lead, use "Designed and implemented". |
| "Developed 10+ … pipelines …" | Too long (about 45 words). Split it or trim it: *"Built 10+ Data Cloud pipelines (Data Streams → DLO → DMO → Data Transforms → Data Actions) with Data Cloud-triggered Flows that preserved parent-child and lookup relationships across orgs."* |
| "Batch, Queueable, Schedulable… 500K+… 40%" | Strong. This one bullet mixes **Apex batch** and **LWC dashboards**. Split it into two bullets so the LWC work stands on its own. Say what the 40% was measured against (for example, "from ~5h to ~3h"). |
| "FLS and CRUD checks in 20+ with sharing controllers" | Good. Consider mentioning `WITH USER_MODE` / `Security.stripInaccessible` if you used them, since they are modern keywords. |
| "90% Apex test coverage…" | Fine. Panels care more about *assertions* than coverage. Be ready to talk about that (see Apex/07-Testing). |

### Agentforce bullets
- "Led adoption… mentoring 10+ interns… 6+ POCs" → excellent leadership signal for a 3+ year panel. Name one POC that went to production.
- "WhatsApp… 50%" → strong. Be ready to explain **how 50% was measured** (case volume before and after, over what period). Add the channel tech if true: *"via Enhanced Messaging for WhatsApp / Messaging for In-App and Web"*.

### Zoho bullet
- No metric. Add a volume (for example, "~X invoices/payments per month", "replaced Y hours of manual entry").
- Mention **loop prevention / idempotency** if you built it ("using External IDs and upsert for idempotent sync"), because it is a top integration interview topic.

### Research Internship
- For developer roles, cut it to **one bullet** and keep the Springer publication (it signals rigour): *"Co-authored a Springer paper on palm-print + iris multimodal biometrics (97.6% accuracy, hybrid JSO–CSO feature selection)."* The freed space can go to Salesforce work.

### Project — BRD-Jira Multi-Agent Orchestrator
- A strong differentiator in 2026, because AI-assisted delivery is a hot topic. Add the **tech stack** (which LLM/agent framework, MCP servers, Jira API, Salesforce CLI) so it doesn't read as vague.
- "now used across later modules" is good adoption proof. Add a metric if you have one (for example, "cut review effort from ~N days to ~M hours").

### Education
- Remove the **CBSE X and XII** rows. At 2+ years they take space and add nothing. Keep: `B.Tech, Delhi Technological University, 2024 — CGPA 8.81/10` on one line (also mention the branch, e.g. CSE/IT).

### Skills — suggested rewrite
```
Salesforce Dev: Apex (Triggers, Batch, Queueable, Schedulable, @future), SOQL/SOSL, LWC, Platform Events,
                Apex REST, Named Credentials, Flow Builder (Record-Triggered, Screen, Autolaunched)
Data & AI:      Data Cloud / Data 360 (Data Streams, DLO/DMO, Identity Resolution, Data Transforms,
                Data Actions, Calculated Insights), Agentforce (Topics, Actions, Prompt Builder)
Integration:    REST/SOAP APIs, OAuth 2.0, Zoho Books/Flows, Postman
Quality/DevOps: Apex Test Classes, HttpCalloutMock, Test Data Factory, Git, SFDX/sf CLI, (CI/CD if true)
Security:       FLS/CRUD, USER_MODE, Sharing Rules, Permission Sets
Languages:      JavaScript, Python, SQL, HTML/CSS
```
Only list things you can answer 5 questions on. Everything on the resume is fair game.

### Certifications
| Cert | Priority | Why |
|---|---|---|
| **Platform Developer I** | 🔴 Do now | Baseline filter for developer roles at partners. |
| Platform Developer II | 🟠 Next 6 months | Strongly separates you at 3–5 year level. |
| Administrator | 🟡 Optional | Many partners like it. Your Admin folder prep covers most of it. |
| JavaScript Developer I | 🟡 Optional | Signals LWC depth. |
| AI Associate / Data Cloud / Agentforce | ✅ Have the key ones | |

---

## 3. Formatting
- Keep it to **1 page**. Once you remove the CBSE rows and trim the research section, it fits comfortably.
- The bullets are very dense. Aim for **≤ 2 lines per bullet**.
- Use consistent tense (past tense for finished work, present for ongoing).
- Check the PDF text with an ATS parser (copy-paste the PDF text into a plain editor). LaTeX résumés sometimes break ligatures ("ﬁ") or icons.

---

## 4. "Numbers Defense" Sheet — memorise these before every interview

Each number on your resume will be challenged. Fill in the real answers:

| Claim | Likely question | Your real answer (fill in) |
|---|---|---|
| 15+ objects | Which ones? Which was hardest? | |
| 10+ pipelines | Walk me through one end-to-end. | |
| 500K+ records/night | Which object? Batch size? How long does it take? | |
| 40% faster | From what to what? What change gave the gain? | |
| 20+ controllers | How did you enforce FLS — describe calls, stripInaccessible, or USER_MODE? | |
| 90% coverage | How did you test the batch and callouts? | |
| 10+ interns, 6+ POCs | Which POC went to production? | |
| 20+ knowledge docs | How were they chunked/indexed? How did you keep them fresh? | |
| 50% fewer manual cases | Baseline? Measurement window? | |
| 6 Zoho objects | Which? How did you prevent sync loops? | |
| 30+ Jira tickets | What were the 4 stages? Which LLM? | |
