# 07 – Integration Rapid-Fire Q&A (100)

> Short answers (1–3 lines) for last-day revision. Numeric limits change between releases — verify in current docs before quoting them.

## Table of Contents
- Q1–Q20: Callouts, Limits & Async
- Q21–Q40: Inbound APIs & Authentication
- Q41–Q60: Events, CDC & Messaging
- Q61–Q80: Patterns, Data & Tools
- Q81–Q100: Testing, Security, Zoho & Project

---

## Callouts, Limits & Async

### Q1. How many callouts can one transaction make?
100 (sync or async), with a 120-second cumulative timeout.

### Q2. What is the default callout timeout, and the max?
10 seconds default; settable up to 120 seconds with `req.setTimeout(ms)`.

### Q3. What is the callout request/response size limit?
6 MB sync / 12 MB async for the request and response bodies (also bounded by heap).

### Q4. What does "uncommitted work pending" mean?
A callout was attempted after DML in the same transaction. Do the callout first or move it to async.

### Q5. Can a trigger make a callout directly?
No, not synchronously. Enqueue a Queueable (`Database.AllowsCallouts`) or `@future(callout=true)`, or publish a Platform Event.

### Q6. Queueable vs `@future` for callouts?
Queueable: accepts sObjects/complex types, chainable, returns a job ID. `@future`: primitives only, no chaining, cannot be called from batch or another future.

### Q7. What interface lets Batch Apex make callouts?
`Database.AllowsCallouts`.

### Q8. What is a Named Credential?
A metadata record that stores an endpoint and its authentication so Apex calls `callout:Name/path` without secrets in code.

### Q9. Named Credential vs Remote Site Setting?
A Named Credential includes auth and implicitly allows the endpoint. A Remote Site Setting only whitelists a URL.

### Q10. What is an External Credential?
The newer part of the Named Credential model that holds the auth protocol, principals and permission-set mapping. A Named Credential references it.

### Q11. What is a Continuation?
An async callout mechanism for Visualforce/Aura/LWC that frees the request thread while waiting (up to 3 callouts, 120 s).

### Q12. How do you set an HTTP header and body in Apex?
`req.setHeader('Content-Type','application/json'); req.setBody(JSON.serialize(obj));`

### Q13. How do you read the status of a response?
`res.getStatusCode()`, `res.getStatus()`, `res.getBody()`.

### Q14. Typed vs untyped JSON parsing?
`JSON.deserialize(str, Type)` maps to a class (typed, safer). `JSON.deserializeUntyped` returns `Map<String,Object>` (flexible, more heap).

### Q15. What is `JSON.serializePretty` for?
Human-readable output (logs); avoid in payloads, it adds size.

### Q16. How do you send a callout with a query string safely?
`EncodingUtil.urlEncode(value, 'UTF-8')` for each parameter.

### Q17. How do you chain Queueables?
Call `System.enqueueJob(next)` from `execute`; only one child job per execution.

### Q18. Max Queueable jobs enqueued per transaction?
50 in a synchronous transaction; 1 from within a Queueable.

### Q19. How many Batch jobs run concurrently?
5 active; up to 100 more wait in the Flex Queue.

### Q20. What does `Database.Stateful` do?
Keeps instance variables between batch `execute` calls (state is serialised each time, so keep it small).

---

## Inbound APIs & Authentication

### Q21. What annotation exposes an Apex class as REST?
`@RestResource(urlMapping='/path/v1/*')` with `global` class and `@HttpGet/@HttpPost/@HttpPut/@HttpPatch/@HttpDelete` methods.

### Q22. How do you read the request body in Apex REST?
`RestContext.request.requestBody.toString()`.

### Q23. How do you set an HTTP status in Apex REST?
`RestContext.response.statusCode = 400;`

### Q24. Does Apex REST enforce sharing and CRUD/FLS?
No. It runs in system mode unless you use `with sharing` and `WITH USER_MODE`/`Security.stripInaccessible`.

### Q25. Where does Apex REST live in the URL?
`/services/apexrest/<urlMapping>`.

### Q26. Standard REST API vs custom Apex REST?
Standard: CRUD/query/describe, no code. Apex REST: custom logic, multi-object transactions, a contract tailored to the caller.

### Q27. What is the idempotency key for?
Lets the server recognise a repeated request and return the earlier result instead of repeating the work.

### Q28. Which HTTP codes should a sender retry?
Timeouts, 429, 500, 502, 503, 504. Not 400, 401 (after a refresh), 403, 404, 422.

### Q29. What does an upsert need to be idempotent?
An External ID field (marked External ID, ideally unique) on the target object.

### Q30. What is a Connected App?
The OAuth client definition in the org (callback URL, scopes, policies) that external systems use to authenticate to Salesforce.

### Q31. Name common OAuth flows.
Web server (authorization code), JWT bearer, client credentials, refresh token, device. User-agent/username-password are discouraged.

### Q32. When use JWT bearer flow?
Server-to-server with no user interaction; the app signs a JWT with a private key and Salesforce validates with the uploaded certificate.

### Q33. Client credentials flow?
Server-to-server using client ID/secret, running as a pre-assigned "run as" integration user.

### Q34. What is a refresh token?
A long-lived credential used to get new access tokens without user login.

### Q35. What is the OAuth `scope` for API access?
`api` (plus `refresh_token` / `offline_access` for refresh tokens).

### Q36. What is an integration user?
A dedicated API-only user with a minimal permission set, so audit, limits and revocation are clean.

### Q37. How do you restrict the integration user's access?
Permission set with only needed object/field access and Apex class access; IP restrictions/login hours via profile or Connected App policy.

### Q38. What is the API request limit based on?
Org edition and licences, in a rolling 24 hours. See `/services/data/vXX.X/limits`.

### Q39. What does `REQUEST_LIMIT_EXCEEDED` mean?
API (or concurrent request) limit exhausted. Reduce calls, batch, or request more capacity.

### Q40. How do you version an Apex REST API?
Put the version in the URL (`/v1/`, `/v2/`) and keep old versions until clients migrate.

---

## Events, CDC & Messaging

### Q41. What is a Platform Event?
A custom `__e` object published and subscribed over an event bus for decoupled messaging.

### Q42. How do you publish one from Apex?
`EventBus.publish(new Order_Update__e(...))`; check `Database.SaveResult`.

### Q43. Who can subscribe to Platform Events?
Apex triggers, Flows, LWC/Aura (`empApi`), CometD clients, Pub/Sub API clients.

### Q44. Event retention and replay?
High-volume events are retained 72 hours (verify). Subscribers use a `replayId` to resume.

### Q45. `PublishAfterCommit` vs `PublishImmediately`?
After-commit publishes only if the transaction succeeds. Immediately publishes regardless of rollback (useful for error logging).

### Q46. What is Change Data Capture?
Automatic change events (create/update/delete/undelete) for enabled objects, published on `/data/<Object>ChangeEvent`.

### Q47. What does a CDC event contain?
A `ChangeEventHeader` (entityName, changeType, changedFields, recordIds, commitUser, transactionKey) plus the changed field values.

### Q48. CDC retention?
3 days (verify).

### Q49. How do you avoid CDC echo from your own integration user?
Check `commitUser` in the header and ignore changes made by the integration user.

### Q50. What is an Outbound Message?
A declarative SOAP push of selected fields to an endpoint, retried for up to 24 hours. Legacy; prefer Flow/Platform Events.

### Q51. What is the Pub/Sub API?
A gRPC-based API to publish and subscribe to events (PE, CDC), replacing much CometD/Streaming API use.

### Q52. What is the Streaming API / PushTopic?
The older CometD subscription to SOQL-query-based PushTopics and generic streaming. Mostly superseded by PE/CDC.

### Q53. Are platform events delivered exactly once?
No, at least once. Subscribers must be idempotent.

### Q54. Event delivery limits?
Hourly publish and 24-hour delivery allocations apply (verify in current docs); monitor via `PlatformEventUsageMetric`.

### Q55. What is a Platform Event trigger's user?
The Automated Process user by default; configurable to a specific user.

### Q56. How are failed event-trigger runs retried?
Throw `EventBus.RetryableException` (limited retries, then dropped).

### Q57. Can Flow subscribe to Platform Events?
Yes, a platform-event-triggered Flow.

### Q58. PE vs CDC in one line?
PE = "this business thing happened" with your payload. CDC = "this record changed" automatically.

### Q59. Fire-and-forget vs request-reply?
Fire-and-forget: send and move on (events). Request-reply: wait for a response (callout).

### Q60. What is the outbox pattern?
Commit the change and an "outbound message" row in the same transaction; a separate process delivers it, so no data is lost when the target is down.

---

## Patterns, Data & Tools

### Q61. Name the six Salesforce integration patterns.
Request & Reply, Fire & Forget, Batch Data Synchronization, Remote Call-In, UI Update Based on Data Changes, Data Virtualization.

### Q62. Which pattern is Salesforce Connect?
Data Virtualization.

### Q63. What is an External ID field?
A custom indexed field marked External ID that stores the source system's key, used for upsert and relationship linking.

### Q64. How do you relate a child to a parent by External ID in the REST API?
Use `"Account": {"Zoho_Id__c": "123"}` in the body, or reference `Account__r.Zoho_Id__c` on upsert.

### Q65. Bulk API 2.0 vs REST for large data?
Bulk 2.0 for thousands to millions of rows (async CSV jobs). REST for small, interactive volumes.

### Q66. Max records per sObject Collections call?
200.

### Q67. Composite API subrequest limit?
25 subrequests per call, with `@{referenceId.field}` references.

### Q68. Composite Graph?
Multiple dependency graphs in one call (up to 500 nodes), each graph atomic.

### Q69. Salesforce Connect adapters?
OData 2.0/4.0, Cross-Org, and custom Apex adapters.

### Q70. External object suffix?
`__x`.

### Q71. Downsides of external objects?
Live-callout latency, limited reporting/automation, extra licence cost.

### Q72. Batch size for callout batches?
Often 50–200; one callout per record means scope must stay under 100.

### Q73. How do you avoid hitting an external rate limit?
Bulk endpoints, caching, a throttled queue drain, honour `Retry-After`, and middleware throttling.

### Q74. What is a circuit breaker?
After repeated failures, stop calling for a cool-down period and probe periodically before resuming.

### Q75. What is exponential backoff?
Increasing the wait between retries (2, 4, 8, 16 minutes), usually with jitter.

### Q76. What is a dead-letter record?
A message that exhausted retries and is parked for manual review.

### Q77. What is reconciliation?
Periodically comparing counts, IDs and hashes between systems to detect drift.

### Q78. Middleware vs point-to-point?
Middleware: many systems, transformation, throttling, central monitoring. Point-to-point: few systems, low volume, cheaper.

### Q79. System of record?
The system that owns the truth for a data entity; other systems copy or reference it.

### Q80. Conflict resolution strategies?
Last-write-wins, source-of-truth by object/field, version/timestamp comparison, or manual review queue.

---

## Testing, Security, Zoho & Project

### Q81. Can tests make real callouts?
No. Use `Test.setMock(HttpCalloutMock.class, mock)`.

### Q82. How do you mock multiple endpoints?
`MultiStaticResourceCalloutMock`, or a custom `HttpCalloutMock` that switches on `req.getEndpoint()`.

### Q83. Where do you set the mock?
Before `Test.startTest()` (before the callout code runs).

### Q84. How do you test Queueable callouts?
Enqueue between `Test.startTest()` and `Test.stopTest()`, which runs the job synchronously.

### Q85. How do you test an Apex REST class?
Create `RestRequest`/`RestResponse`, set `RestContext.request/response`, call the static method, assert results.

### Q86. How do you simulate a failure?
Mock returns 500/429/400, or a mock that throws `CalloutException`.

### Q87. What should callout tests assert?
Outcome fields, log rows, retry state and request content (method, headers, body), not just coverage.

### Q88. How do you keep secrets out of code?
Named/External Credentials, Protected Custom Metadata/Settings, never hard-coded.

### Q89. How do you make endpoints environment-aware?
Separate Named Credentials per environment deployed with env-specific config; sandbox refresh scripts reset them.

### Q90. How do you secure an inbound webhook?
OAuth via Connected App (preferred), or HMAC signature validation plus IP allow-list, TLS only, and least-privilege user.

### Q91. How do you validate a webhook HMAC in Apex?
`Crypto.generateMac('hmacSHA256', Blob.valueOf(body), Blob.valueOf(secret))`, compare with the header value (constant-time compare where possible).

### Q92. What did Zoho Flow do in your project?
[It received Zoho Books events, mapped fields in Deluge and called the Salesforce Apex REST endpoint; Flow's run history aided troubleshooting.]

### Q93. What is Deluge?
Zoho's scripting language used in Flow, Books custom functions and Creator for maps, lists, `invokeurl` and data transformation.

### Q94. How did you authenticate Zoho Books from Salesforce?
[OAuth 2.0 via an Auth Provider/External Credential with a Named Credential, scopes `ZohoBooks.*`, data-centre-specific domains.]

### Q95. How many objects did you integrate and in which direction?
[Six objects, bidirectional where noted: e.g. Account, Contact, Item, Invoice, Payment, Estimate; financial documents owned by Zoho.]

### Q96. How did you avoid infinite loops?
[Source marker field plus changed-fields filter plus last-modified comparison, plus ignoring the integration user.]

### Q97. How did you handle failures?
[Integration log object, retry on transient codes with backoff, failed rows surfaced for ops, nightly reconciliation.]

### Q98. How did you test the integration?
[HttpCalloutMock for each Zoho response type, Apex REST tests for idempotency and bulk, Deluge sample-payload tests, UAT with finance.]

### Q99. What was the Data Cloud cross-org sync?
[Salesforce data ingested to Data Cloud, mapped to DMOs and shared/activated to a second org so it sees the same data; refresh cadence N.]

### Q100. What would you improve in your project?
[Move to CDC/Platform Events for outbound, central retry/logging framework, automated reconciliation, version-controlled Deluge, per-environment credentials.]
