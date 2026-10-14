---
name: interview-doc
description: Write, extend, or finish Salesforce interview Q&A Markdown files in this repo (Apex, LWC, Integration, Data Cloud, Agentforce, Admin, etc.) in a token-efficient way. Use when the user asks to add questions, finish an incomplete file or folder, add a new topic folder, or check doc progress.
---

# Interview Doc Writing (token-efficient)

## Step 1 — Check state cheaply (never read whole files to check progress)
```bash
bash .claude/skills/interview-doc/scripts/status.sh            # all folders
bash .claude/skills/interview-doc/scripts/status.sh 02-LWC     # one folder
```
This shows question count, line count and last question per file, and flags stubs.

## Step 2 — Plan the smallest unit of work
- Work on **one file at a time**. Finish it before starting the next.
- Hand writing to the `doc-writer` agent (Sonnet). **Run at most 2 agents at once.** Never fan out across many folders in parallel. Queue them.
- Give the agent the exact file path, the missing range (e.g. "append Q47–Q140"), and the target count. Do not paste whole files into the prompt.
- Default targets (raise them only if the user asks): concept files ~40 Qs, scenario/coding files ~25, rapid-fire ~100 one-to-three-line answers.

## Step 3 — Style conventions (match the existing files)
- Top of each file: `# Title`, one-line purpose, then a `## Table of Contents`.
- Concept questions: `### Q<n>. [Basic|Intermediate|Advanced] Question`
- Coding questions: `### Q<n>. Title  — 🟢 Easy | 🟡 Medium | 🔴 Hard`, followed by **Problem:**, **Solution:** (code), **Explanation:**, **Follow-ups:**
- Code fences: ```apex, ```javascript, ```html, ```json, ```xml, ```sql
- Optional extras: `**Interview tip:**`, `**Tie to your experience:**` (resume projects: Data Cloud multi-org sync, 500K-record batches, Zoho integration, Agentforce WhatsApp agent, BRD-Jira orchestrator)
- LWC coding questions stay **basic** (parent-child, events, @wire/imperative Apex, datatable, forms).
- Flag release-dependent facts with "(verify in current release notes)". Never invent APIs or limits.
- Each folder has a `README.md` listing its files and a study order. Update the root `README.md` when adding a folder.

## Step 4 — Finish
Run `status.sh` on the folder and report the counts. Don't re-read the files you wrote.
