# 01 - Apex Interview Prep (3+ Years Salesforce Developer)

Q&A-style prep notes for Apex, aimed at moving from ~2 years of experience (Myridius, Education Cloud, Data Cloud multi-org sync, high-volume Batch/Queueable processing, FLS/CRUD hardening, 90% test coverage) to 3+ year developer roles.

Each file starts with a table of contents. Questions use the `### Q<n>. [Basic|Intermediate|Advanced]` format and include code, interview tips, follow-ups and "Tie to your experience" hints.

## Files

| # | File | Focus |
|---|------|-------|
| 01 | [01-Apex-Fundamentals.md](01-Apex-Fundamentals.md) | Data types, collections, OOP, static vs instance, sharing keywords, exceptions, DML vs Database methods, savepoints, transaction context |
| 02 | [02-Triggers-and-Frameworks.md](02-Triggers-and-Frameworks.md) | Context variables, recursion, handler frameworks, bypass, mixed DML, full order of execution, trigger coding scenarios |
| 03 | [03-SOQL-SOSL.md](03-SOQL-SOSL.md) | Relationship/aggregate/semi-anti joins, TYPEOF, selectivity and indexes, query plan, USER_MODE, dynamic SOQL, SOSL, LDV, plus write-the-query exercises |
| 04 | [04-Asynchronous-Apex.md](04-Asynchronous-Apex.md) | @future, Queueable (Finalizers, AsyncOptions), Batch, Schedulable, Platform Events, CDC, flex queue, 500K+ record scenarios |
| 05 | [05-Governor-Limits-and-Performance.md](05-Governor-Limits-and-Performance.md) | Limits table, common limit errors and fixes, row locks and data skew, Limits class, Platform Cache, debugging |
| 06 | [06-Security-in-Apex.md](06-Security-in-Apex.md) | Sharing in code, FLS/CRUD, stripInaccessible, USER_MODE, Apex managed sharing, injection/XSS, Named Credentials, Shield |
| 07 | [07-Testing.md](07-Testing.md) | Test best practices, data factory, startTest/stopTest, runAs, callout mocks, async/event testing, Stub API, Assert class, coverage rules |
| 08 | [08-Design-Patterns-and-Best-Practices.md](08-Design-Patterns-and-Best-Practices.md) | Enterprise patterns (Service/Selector/Domain/UoW), Singleton, Factory, Strategy, DI via metadata, logging, SOLID, code review checklist |
| 09 | [09-Scenario-and-Coding-Questions.md](09-Scenario-and-Coding-Questions.md) | Hands-on coding problems with full solutions, plus tricky "what is the output" questions |
| 10 | [10-Rapid-Fire-QA.md](10-Rapid-Fire-QA.md) | 100+ short Q&A for last-minute revision |
| 11 | [11-Coding-Interview-Bank-Triggers-Batch-Async.md](11-Coding-Interview-Bank-Triggers-Batch-Async.md) | ~80 "write the code" questions by topic (Triggers, Batch, Queueable, @future, Schedulable, Platform Events, test classes, find-the-bug), each rated 🟢 Easy / 🟡 Medium / 🔴 Hard |

## Suggested Study Order

1. **Foundation (Days 1-2):** `01-Apex-Fundamentals` then `05-Governor-Limits-and-Performance` - limits shape every later answer.
2. **Core daily work (Days 3-4):** `02-Triggers-and-Frameworks` then `03-SOQL-SOSL` (do the write-the-query exercises without looking at answers).
3. **Your strongest story (Day 5):** `04-Asynchronous-Apex` - rehearse your Data Cloud sync / 500K-record batch design end to end (scope size, Stateful, error handling, retries, monitoring).
4. **Quality and safety (Days 6-7):** `06-Security-in-Apex` (FLS in 20+ controllers story) then `07-Testing` (90% coverage, HttpCalloutMock, Zoho integration mocks).
5. **Senior-level signal (Day 8):** `08-Design-Patterns-and-Best-Practices` - be ready to explain *why* you would structure code a certain way.
6. **Practice (Days 9-10):** `09-Scenario-and-Coding-Questions` - write solutions by hand / in VS Code before reading the answer; time yourself. Then work through `11-Coding-Interview-Bank-Triggers-Batch-Async` topic by topic, Easy → Hard.
7. **Night before / morning of:** `10-Rapid-Fire-QA`.

## How to Use

- Read the question, answer it out loud first, then compare.
- For every "Tie to your experience" hint, prepare a 60-90 second STAR story (Situation, Task, Action, Result with numbers).
- Governor limits and release-specific features change; verify anything version-dependent against the latest Salesforce release notes and the "Execution Governors and Limits" page before the interview.
