# 03 - Architecture Scenarios and Tradeoffs

For each prompt, clarify scale, consistency, latency, security, and operational constraints first. There is rarely one universally correct Salesforce design.

## Table of Contents

1. [Process a 500K-record synchronization](#1-process-a-500k-record-synchronization)
2. [Design a multi-org education data flow](#2-design-a-multi-org-education-data-flow)
3. [Build a high-volume operational dashboard](#3-build-a-high-volume-operational-dashboard)
4. [Reduce parent-record lock contention](#4-reduce-parent-record-lock-contention)
5. [Review an architecture proposal](#5-review-an-architecture-proposal)

## 1. Process a 500K-record synchronization

### Scenario
A nightly process must reconcile records between Salesforce and another org. Failures must be restartable, and the process must not monopolize synchronous transactions.

### Answer outline
- Confirm source of truth, delta strategy, acceptable lag, delete semantics, and conflict resolution.
- Use an indexed watermark or other selective start query, then process bounded scopes asynchronously.
- Use stable external IDs and idempotent upserts; persist per-record outcomes or durable checkpoints so retries do not duplicate work.
- Tune batch size based on CPU, heap, callouts, locking, and downstream limits rather than choosing the maximum by default.
- Add reconciliation counts, error classification, retry policy, backlog alerts, and a safe restart procedure.

## 2. Design a multi-org education data flow

### Scenario
Two Salesforce orgs own separate education programs. A central experience needs a unified learner view, while updates must return to the owning org.

### Answer outline
- Define ownership for learner identity, enrollment, program, and consent data before choosing the transport.
- Preserve an org/source key with each source record ID; IDs from separate orgs are not globally unique.
- Choose between near-real-time events and scheduled/bulk synchronization based on latency, volume, and recovery needs.
- Keep a durable correlation key and explicit routing metadata for write-back; validate the target org and record before mutation.
- Document field-level source precedence, conflict behavior, data retention, authentication, and failure ownership.

## 3. Build a high-volume operational dashboard

### Scenario
An LWC dashboard combines current Salesforce records with historical metrics from a large external or Data Cloud dataset.

### Answer outline
- Separate operational actions from analytical queries; do not force a large historical scan through a synchronous Apex request.
- Aggregate or precompute metrics in the system best suited to the data volume, then expose a narrow read API.
- Use LDS/UI API for ordinary Salesforce record data and a cacheable endpoint for suitable read-only summaries.
- Define freshness, pagination, loading/error states, cache invalidation, and what the user sees when one source is unavailable.
- Enforce authorization at each data boundary and return only fields needed by the page.

## 4. Reduce parent-record lock contention

### Scenario
A bulk import creates many child records under a small number of parent records and intermittently fails with `UNABLE_TO_LOCK_ROW`.

### Answer outline
- Identify which automation updates or locks the shared parent, including roll-ups, triggers, and sharing recalculation.
- Reduce unnecessary parent writes and keep transactions short; avoid unrelated updates to the same hot parent.
- Partition or sort work by parent where the load path permits it, and tune concurrency based on observed contention.
- Use bounded retries for transient lock errors, while keeping operations idempotent.
- Consider data-model or ownership changes only after measuring the lock source and confirming business constraints.

## 5. Review an architecture proposal

### Prompt
A proposal adds a synchronous callout from a record-triggered Flow, stores a bearer token in a custom label, and retries every failure immediately.

### Review checklist
- Move outbound work to a supported asynchronous integration pattern so a remote outage does not block the Salesforce transaction.
- Store authentication configuration in Named Credentials / External Credentials, not a label or source code.
- Classify retryable and permanent errors; use bounded backoff, idempotency, and a dead-letter or review path.
- Define durable status, correlation IDs, monitoring, replay authorization, and reconciliation.
- Test bulk behavior, timeouts, throttling, duplicate delivery, and credential rotation.
