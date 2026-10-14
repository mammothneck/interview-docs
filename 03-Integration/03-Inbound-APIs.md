# 03 – Inbound APIs (External Systems → Salesforce)

> Focus: Apex REST & SOAP, standard REST/SOAP/Composite/Bulk/UI APIs, Connected Apps vs External Client Apps, OAuth 2.0 flows, scopes, IP restrictions.
> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

---

## Table of Contents

**A. Apex REST**
- Q1. What is an Apex REST service? Minimal example.
- Q2. Explain `@RestResource` URL mapping rules.
- Q3. Which HTTP annotations exist and what are the rules?
- Q4. What is `RestContext`? `RestRequest` and `RestResponse` members.
- Q5. Two styles of reading input – method params vs raw body. Which is better?
- Q6. Write a bulk-safe, idempotent POST endpoint with proper status codes.
- Q7. How do you read URL path parameters and query parameters?
- Q8. How do you return custom status codes and error bodies?
- Q9. Does Apex REST respect sharing/FLS?
- Q10. How do you version Apex REST APIs?
- Q11. What URL does an external client call? What about namespaces?
- Q12. Governor limits inside Apex REST.
- Q13. Apex REST vs standard REST API – when to build custom?

**B. Apex SOAP**
- Q14. How do you expose an Apex SOAP web service?
- Q15. Enterprise WSDL vs Partner WSDL vs custom Apex WSDL.

**C. Standard REST API**
- Q16. Core REST API resources you should know.
- Q17. How do you upsert via REST using an External ID?
- Q18. How do you query via REST? `query` vs `queryAll`, pagination.
- Q19. What does the `/limits` resource return?
- Q20. How do you handle REST API versioning?

**D. Composite APIs**
- Q21. Composite API family overview.
- Q22. `/composite` – referenceId, allOrNone example.
- Q23. `/composite/batch` – how does it differ?
- Q24. `/composite/tree` – parent-child inserts.
- Q25. `/composite/sobjects` (sObject Collections).
- Q26. `/composite/graph` – what problem does it solve?
- Q27. Which composite resource would you pick for which case?

**E. Bulk API**
- Q28. What is Bulk API 2.0 and how does a job flow?
- Q29. Bulk API 2.0 vs Bulk API 1.0.
- Q30. Bulk API 2.0 query jobs.
- Q31. Serial vs parallel mode, and record locking.
- Q32. Bulk API limits you should know.
- Q33. When would you use Bulk API vs REST/Composite?

**F. SOAP / UI / GraphQL / Other APIs**
- Q34. When is SOAP API still used?
- Q35. What is the UI API?
- Q36. What is the Salesforce GraphQL API?
- Q37. Metadata API vs Tooling API.

**G. Connected Apps & External Client Apps**
- Q38. What is a Connected App?
- Q39. What are External Client Apps (ECAs) and how do they differ?
- Q40. Important Connected App OAuth policies.
- Q41. What does "Admin approved users are pre-authorized" mean?

**H. OAuth 2.0**
- Q42. Explain OAuth 2.0 roles and tokens.
- Q43. Web Server (Authorization Code) flow + PKCE.
- Q44. JWT Bearer flow.
- Q45. Client Credentials flow.
- Q46. Username-Password flow – why discouraged?
- Q47. Device flow.
- Q48. Refresh Token flow.
- Q49. User-Agent (implicit) flow – status.
- Q50. Which flow for which scenario? (decision table)
- Q51. What are OAuth scopes? Common Salesforce scopes.
- Q52. Access token vs refresh token vs ID token.
- Q53. How do you revoke tokens?
- Q54. OAuth vs Session ID – why not pass session IDs around?

**I. Network Security**
- Q55. IP restrictions – profile login IP ranges vs Trusted IPs vs Connected App IP relaxation.
- Q56. How do you lock down an inbound integration end-to-end?
- Q57. How do you expose an endpoint to an unauthenticated caller (webhook)?
- Q58. How do you validate webhook signatures (HMAC)?

---

## A. Apex REST

### Q1. What is an Apex REST service? Minimal example. [Basic]

A custom REST endpoint written in Apex, exposed at `/services/apexrest/...`. Used when standard APIs aren't enough (custom logic, multi-object operations in one call, custom payload format).

```apex
@RestResource(urlMapping='/zoho/v1/payments/*')
global with sharing class ZohoPaymentResource {
    @HttpGet
    global static Payment__c getPayment() {
        String zohoId = RestContext.request.requestURI.substringAfterLast('/');
        return [SELECT Id, Amount__c, Status__c FROM Payment__c WHERE Zoho_Payment_Id__c = :zohoId LIMIT 1];
    }
}
```
Class must be `global`; methods `global static`.

---

### Q2. Explain `@RestResource` URL mapping rules. [Intermediate]

- Relative to `https://<mydomain>.my.salesforce.com/services/apexrest/`.
- Case-sensitive; may contain a `*` wildcard (e.g., `/invoices/*`).
- Max 255 characters.
- Must be unique per org (and per namespace).
- With a managed package namespace: `/services/apexrest/ns/invoices/...`.

---

### Q3. Which HTTP annotations exist and what are the rules? [Basic]

`@HttpGet`, `@HttpPost`, `@HttpPut`, `@HttpPatch`, `@HttpDelete`.
- Each annotation can be used **only once per class**.
- Methods must be `global static`.
- GET/DELETE cannot take method parameters from body (use URL/params).
- Return types: void, primitives, sObjects, lists/maps of supported types, Apex user-defined classes (serialized to JSON/XML automatically).

---

### Q4. What is `RestContext`? `RestRequest` and `RestResponse` members. [Basic]

`RestContext.request` (`RestRequest`):
- `httpMethod`, `requestURI`, `resourcePath`, `params` (Map of query params), `headers` (Map), `requestBody` (Blob), `remoteAddress`.

`RestContext.response` (`RestResponse`):
- `statusCode`, `responseBody` (Blob), `addHeader(name, value)`, `headers`.

```apex
RestRequest req = RestContext.request;
String status = req.params.get('status');
String corrId = req.headers.get('X-Correlation-Id');
String body = req.requestBody.toString();
```

---

### Q5. Two styles of reading input – method params vs raw body. Which is better? [Intermediate]

**Style 1 – method parameters** (platform deserializes top-level JSON keys into params):
```apex
@HttpPost
global static String create(String invoiceId, Decimal amount) { ... }
// body: {"invoiceId":"123","amount":100}
```
**Style 2 – raw body** (you control parsing):
```apex
@HttpPost
global static void create() {
    InvoiceDTO dto = (InvoiceDTO) JSON.deserialize(RestContext.request.requestBody.toString(), InvoiceDTO.class);
}
```
**Prefer Style 2** for integrations: full control of errors, can accept arrays at top level, custom status codes, versioned DTOs, tolerant parsing, and you can log the raw payload. Style 1 fails with a platform error for malformed JSON you can't customize.

---

### Q6. Write a bulk-safe, idempotent POST endpoint with proper status codes. [Advanced]

```apex
@RestResource(urlMapping='/zoho/v1/invoices')
global with sharing class ZohoInvoiceUpsertResource {

    global class InvoiceIn {
        public String invoice_id;       // Zoho ID (External ID in SF)
        public String customer_id;      // Zoho customer ID → Account.Zoho_Customer_Id__c
        public String invoice_number;
        public String status;
        public Decimal total;
        public Decimal balance;
        public Datetime last_modified_time;
    }
    global class ResultOut {
        public String invoice_id; public Boolean success; public String sfId; public String error;
    }

    @HttpPost
    global static void upsertInvoices() {
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');
        List<InvoiceIn> input;
        try {
            input = (List<InvoiceIn>) JSON.deserialize(RestContext.request.requestBody.toString(), List<InvoiceIn>.class);
        } catch (JSONException e) {
            res.statusCode = 400;
            res.responseBody = Blob.valueOf('{"error":"Malformed JSON"}');
            return;
        }
        if (input == null || input.isEmpty() || input.size() > 200) {
            res.statusCode = 400;
            res.responseBody = Blob.valueOf('{"error":"Send 1-200 invoices"}');
            return;
        }

        IntegrationContext.isInbound = true; // triggers skip outbound sync → loop prevention

        // Stale-update protection
        Set<String> ids = new Set<String>();
        for (InvoiceIn i : input) ids.add(i.invoice_id);
        Map<String, Invoice__c> existing = new Map<String, Invoice__c>();
        for (Invoice__c inv : [SELECT Id, Zoho_Invoice_Id__c, Source_Last_Modified__c
                               FROM Invoice__c WHERE Zoho_Invoice_Id__c IN :ids]) {
            existing.put(inv.Zoho_Invoice_Id__c, inv);
        }

        List<Invoice__c> toUpsert = new List<Invoice__c>();
        List<ResultOut> results = new List<ResultOut>();
        for (InvoiceIn i : input) {
            Invoice__c ex = existing.get(i.invoice_id);
            if (ex != null && ex.Source_Last_Modified__c != null && i.last_modified_time != null
                && i.last_modified_time <= ex.Source_Last_Modified__c) {
                ResultOut r = new ResultOut(); r.invoice_id = i.invoice_id; r.success = true; r.sfId = ex.Id; r.error = 'SKIPPED_STALE';
                results.add(r);
                continue;
            }
            Invoice__c inv = new Invoice__c(
                Zoho_Invoice_Id__c = i.invoice_id,
                Name = i.invoice_number,
                Status__c = i.status,
                Total__c = i.total,
                Balance__c = i.balance,
                Source_Last_Modified__c = i.last_modified_time,
                Account__r = new Account(Zoho_Customer_Id__c = i.customer_id) // relate by External ID
            );
            toUpsert.add(inv);
        }

        List<Database.UpsertResult> urs = Database.upsert(toUpsert, Invoice__c.Zoho_Invoice_Id__c, false);
        Boolean anyFail = false;
        for (Integer k = 0; k < urs.size(); k++) {
            ResultOut r = new ResultOut();
            r.invoice_id = toUpsert[k].Zoho_Invoice_Id__c;
            r.success = urs[k].isSuccess();
            if (r.success) r.sfId = urs[k].getId();
            else { anyFail = true; r.error = urs[k].getErrors()[0].getMessage(); }
            results.add(r);
        }
        res.statusCode = anyFail ? 207 : 200; // 207 Multi-Status for partial success
        res.responseBody = Blob.valueOf(JSON.serialize(results));
    }
}
```

Key points to narrate: bulk input, External ID upsert (idempotent), relationship by External ID (no query for Account Id), stale-update check (ordering), partial success reporting, loop prevention flag, validation of size.

---

### Q7. How do you read URL path parameters and query parameters? [Basic]

```apex
// GET /services/apexrest/zoho/v1/invoices/INV-001?includeLines=true
String path = RestContext.request.requestURI;              // /zoho/v1/invoices/INV-001
String invNo = path.substring(path.lastIndexOf('/') + 1);   // INV-001
Boolean includeLines = 'true'.equalsIgnoreCase(RestContext.request.params.get('includeLines'));
```

---

### Q8. How do you return custom status codes and error bodies? [Intermediate]

Use `void` methods and write to `RestContext.response`:
```apex
RestContext.response.statusCode = 404;
RestContext.response.responseBody = Blob.valueOf(JSON.serialize(new Map<String,String>{
    'errorCode' => 'NOT_FOUND', 'message' => 'Invoice not found'}));
```
If an unhandled exception is thrown, Salesforce returns **500** with a generic error body — always catch and translate.

---

### Q9. Does Apex REST respect sharing/FLS? [Intermediate]

Apex runs in **system mode** for object/field permissions by default. Sharing depends on the class keyword (`with sharing` / `without sharing` / `inherited sharing`). The calling user still must have API access and access to the Apex class (profile/permission set "Apex Class Access"). To enforce CRUD/FLS: `WITH USER_MODE` in SOQL, `Database.insert(recs, AccessLevel.USER_MODE)`, or `Security.stripInaccessible()`.

---

### Q10. How do you version Apex REST APIs? [Intermediate]

Version in the URL mapping: `/zoho/v1/invoices`, `/zoho/v2/invoices` as separate classes sharing a service layer. Keep v1 until callers migrate. Only additive, backward-compatible changes within a version.

---

### Q11. What URL does an external client call? What about namespaces? [Basic]

`POST https://<MyDomain>.my.salesforce.com/services/apexrest/zoho/v1/invoices` with header `Authorization: Bearer <access_token>`. For managed packages: `/services/apexrest/<namespace>/zoho/v1/invoices`. Use the `instance_url` returned by the OAuth token response.

---

### Q12. Governor limits inside Apex REST. [Intermediate]

Synchronous Apex limits apply: 100 SOQL, 150 DML statements, 10,000 DML rows, 10s CPU, 6MB heap, 100 callouts. Request body size limits apply (keep payloads moderate; offload huge loads to Bulk API). Each call also consumes 1 API request from the daily limit. Design endpoints to accept collections (e.g., ≤200 records) to save API calls.

---

### Q13. Apex REST vs standard REST API – when to build custom? [Intermediate]

| Use standard REST/Composite | Use Apex REST |
|---|---|
| Simple CRUD/upsert | Multi-object logic in one transaction |
| Caller can map to SF schema | Caller has its own payload format (Zoho JSON) |
| No code maintenance wanted | Need validation, transformation, idempotency keys, custom responses |
| | Want to hide internal schema (API façade) |

**Tie to your experience:** "We used Apex REST because Zoho Flow sends Zoho-shaped JSON; the endpoint resolved relationships by Zoho IDs, applied stale-update checks, and set the loop-prevention flag."

---

## B. Apex SOAP

### Q14. How do you expose an Apex SOAP web service? [Intermediate]

```apex
global class InvoiceSoapService {
    global class InvoiceInfo {
        webservice String invoiceId;
        webservice Decimal amount;
    }
    webservice static String createInvoice(InvoiceInfo info) {
        insert new Invoice__c(Zoho_Invoice_Id__c = info.invoiceId, Total__c = info.amount);
        return 'OK';
    }
}
```
- Class `global`; methods `webservice static`; inner class fields `webservice`.
- Generate WSDL from the class page (Setup → Apex Classes → WSDL). Clients first log in (Enterprise/Partner WSDL `login()` or OAuth) to get a session, then call `/services/Soap/class/InvoiceSoapService`.
- Use when the partner system is SOAP-only (older ERPs, .NET/Java WCF stacks).

---

### Q15. Enterprise WSDL vs Partner WSDL vs custom Apex WSDL. [Intermediate]

| WSDL | Typing | Use |
|---|---|---|
| Enterprise | Strongly typed, org-specific (includes your custom objects/fields); regenerate when schema changes | Single-org integrations |
| Partner | Loosely typed (generic sObject) | ISVs/multi-org tools |
| Apex (custom) | Only your custom service methods | Exposing custom logic |
| Metadata / Tooling | Metadata ops | Deployment tools |

---

## C. Standard REST API

### Q16. Core REST API resources you should know. [Basic]

Base: `/services/data/vXX.X/`
- `sobjects/` – describe global; `sobjects/Account/` – basic info; `sobjects/Account/describe/`
- `sobjects/Account/{id}` – GET/PATCH/DELETE
- `sobjects/Account/{ExternalIdField}/{value}` – upsert (PATCH), GET by External ID
- `query/?q=SOQL`, `queryAll/` (includes deleted/archived), `search/?q=SOSL`
- `composite/...`, `limits/`, `recent/`, `sobjects/Account/updated/?start=&end=` and `deleted/` (replication)
- `jobs/ingest`, `jobs/query` (Bulk 2.0)
- `ui-api/...`, `graphql`
- `actions/standard/...`, `actions/custom/flow/...` (invoke flows & invocable actions)

---

### Q17. How do you upsert via REST using an External ID? [Basic]

```http
PATCH /services/data/v62.0/sobjects/Account/Zoho_Customer_Id__c/4600000012345
Content-Type: application/json
Authorization: Bearer 00D...

{ "Name": "Acme Pvt Ltd", "BillingCity": "Pune" }
```
Responses: **201 Created** (new) or **200 OK** (updated; older API versions returned 204). Duplicates on the External ID value → **300 Multiple Choices**. Field must be marked External ID (ideally Unique).

---

### Q18. How do you query via REST? `query` vs `queryAll`, pagination. [Basic]

`GET /services/data/v62.0/query?q=SELECT+Id,Name+FROM+Account`
Response has `totalSize`, `done`, `records`, and if `done=false`, `nextRecordsUrl` (`/services/data/v62.0/query/01gxx-2000`). Default batch 2,000 records (configurable with `Sforce-Query-Options: batchSize=` header, 200–2,000). `queryAll` includes deleted (recycle bin) and archived records.

---

### Q19. What does the `/limits` resource return? [Basic]

JSON of org limits with `Max` and `Remaining`, e.g., `DailyApiRequests`, `DailyBulkV2QueryJobs`, `DailyAsyncApexExecutions`, `HourlyPublishedPlatformEvents`, `DataStorageMB`, etc. Middleware can poll it to throttle itself.

---

### Q20. How do you handle REST API versioning? [Basic]

Pin a version in the URL (`v62.0`). Salesforce releases a new version every release (3/year) and maintains backward compatibility for supported versions; very old versions get retired with notice (versions 21.0–30.0 were retired in Summer '25). Upgrade periodically and regression-test.

---

## D. Composite APIs

### Q21. Composite API family overview. [Intermediate]

| Resource | What | Max | Transactional? |
|---|---|---|---|
| `/composite` | Series of dependent subrequests; output of one used in next via `@{refId.field}` | 25 subrequests | Optional `allOrNone` |
| `/composite/batch` | Independent subrequests in one call | 25 | No (each separate); `haltOnError` |
| `/composite/tree/{sObject}` | Insert record trees (parent + children) | 200 records total | Yes – all or nothing |
| `/composite/sobjects` | Create/update/upsert/delete/retrieve collections of records | 200 records (retrieve: up to 2,000 IDs) | Optional `allOrNone` |
| `/composite/graph` | Multiple composite graphs, each transactional, larger node counts | Hundreds of nodes per graph (check current limits) | Each graph all-or-nothing |

All count as **one API call** against the daily limit.

---

### Q22. `/composite` – referenceId, allOrNone example. [Intermediate]

```json
POST /services/data/v62.0/composite
{
  "allOrNone": true,
  "compositeRequest": [
    {
      "method": "PATCH",
      "url": "/services/data/v62.0/sobjects/Account/Zoho_Customer_Id__c/4600000012345",
      "referenceId": "refAccount",
      "body": { "Name": "Acme Pvt Ltd" }
    },
    {
      "method": "GET",
      "url": "/services/data/v62.0/sobjects/Account/Zoho_Customer_Id__c/4600000012345?fields=Id",
      "referenceId": "refAccountGet"
    },
    {
      "method": "POST",
      "url": "/services/data/v62.0/sobjects/Contact",
      "referenceId": "refContact",
      "body": { "LastName": "Sharma", "AccountId": "@{refAccountGet.Id}" }
    }
  ]
}
```
Note: upsert-on-update returns no body Id in some versions, hence the GET; on insert you can reference `@{refAccount.id}`.

---

### Q23. `/composite/batch` – how does it differ? [Intermediate]

Subrequests are **independent** (no referencing), each executed separately (own transaction); `haltOnError: true` stops after first failure. Use for unrelated operations bundled to save round-trips/API calls.

---

### Q24. `/composite/tree` – parent-child inserts. [Intermediate]

```json
POST /services/data/v62.0/composite/tree/Account
{
  "records": [{
    "attributes": {"type": "Account", "referenceId": "acc1"},
    "Name": "Acme",
    "Contacts": { "records": [
      {"attributes": {"type": "Contact", "referenceId": "con1"}, "LastName": "Sharma"}
    ]}
  }]
}
```
Insert-only (no upsert), up to 200 records total, nested via child relationship names. Great for seeding test data or creating an order with lines.

---

### Q25. `/composite/sobjects` (sObject Collections). [Intermediate]

```json
PATCH /services/data/v62.0/composite/sobjects/Invoice__c/Zoho_Invoice_Id__c
{
  "allOrNone": false,
  "records": [
    {"attributes": {"type": "Invoice__c"}, "Zoho_Invoice_Id__c": "INV1", "Status__c": "Paid"},
    {"attributes": {"type": "Invoice__c"}, "Zoho_Invoice_Id__c": "INV2", "Status__c": "Sent"}
  ]
}
```
Up to 200 records per call, mixed object types allowed for create/update (not upsert — upsert is per object & External ID). Best general-purpose bulk-ish REST option for small batches.

---

### Q26. `/composite/graph` – what problem does it solve? [Advanced]

`/composite` is limited to 25 subrequests. Composite Graph lets you send larger sets of related operations organized as multiple graphs; **each graph is atomic** (succeeds or rolls back as a unit) while other graphs proceed. Useful for e.g. creating many orders each with lines and payments, where each order must be consistent but one bad order shouldn't fail the rest.

---

### Q27. Which composite resource would you pick for which case? [Intermediate]

- Dependent steps (create Account → use its Id for Contact) → `/composite`.
- Many unrelated small calls → `/composite/batch`.
- New hierarchical data insert → `/composite/tree`.
- Up to 200 same-shape records upsert/update → `/composite/sobjects`.
- Many independent atomic units of related records → `/composite/graph`.
- Thousands+ records → Bulk API 2.0.

---

## E. Bulk API

### Q28. What is Bulk API 2.0 and how does a job flow? [Intermediate]

REST-based asynchronous API for large data volumes (CSV). Salesforce chunks data internally and processes in parallel.

```
1. POST /jobs/ingest              {object, externalIdFieldName, operation:"upsert", contentType:"CSV", lineEnding}
                                   → jobId, state = Open
2. PUT  /jobs/ingest/{id}/batches  (CSV data)
3. PATCH /jobs/ingest/{id}         {"state":"UploadComplete"}
4. GET  /jobs/ingest/{id}          poll → InProgress → JobComplete | Failed | Aborted
5. GET  /jobs/ingest/{id}/successfulResults/
        /failedResults/   (includes sf__Error column)
        /unprocessedrecords/
```
Operations: insert, update, upsert, delete, hardDelete (needs "Bulk API Hard Delete" permission).

---

### Q29. Bulk API 2.0 vs Bulk API 1.0. [Intermediate]

| | Bulk 1.0 | Bulk 2.0 |
|---|---|---|
| Batching | Client creates batches manually | Automatic chunking |
| Formats | CSV, XML, JSON | CSV (ingest) |
| Serial mode | Supported (concurrencyMode) | Not exposed (parallel; Salesforce manages) |
| PK chunking for queries | Manual header | Automatic |
| Limits | Batches per 24h | Records per 24h |
| Simplicity | More complex | Simpler REST |

Bulk 1.0 still exists; choose 2.0 for new work unless you need serial mode or non-CSV formats.

---

### Q30. Bulk API 2.0 query jobs. [Intermediate]

`POST /jobs/query {"operation":"query" | "queryAll", "query":"SELECT ..."}` → poll → `GET /jobs/query/{id}/results?maxRecords=50000` with `Sforce-Locator` header for paging. Salesforce automatically chunks large queries. Use for extracting millions of records to a warehouse.

---

### Q31. Serial vs parallel mode, and record locking. [Advanced]

Parallel processing can cause `UNABLE_TO_LOCK_ROW` when multiple chunks update children of the same parent (e.g., Contacts of one Account, roll-up summaries, or master-detail). Mitigations: sort CSV by parent ID so children of the same parent land in the same chunk; reduce skew; Bulk 1.0 serial mode if unavoidable; retry failed rows (`failedResults`).

---

### Q32. Bulk API limits you should know. [Intermediate]

(Verify current numbers in docs; commonly quoted values)
- Bulk 2.0 ingest: up to **150,000,000 records per rolling 24h**; upload data up to **150 MB** per job (base64-encoded size); internal chunk of 10,000 records.
- Each chunk processed in separate transaction; per-chunk processing timeouts with automatic retries.
- Bulk API 1.0: **15,000 batches per rolling 24h** (shared with 2.0 accounting in some docs), max 10,000 records / 10 MB per batch.
- Triggers, flows, validation rules **do fire** for Bulk API loads (it's still DML), in chunks of up to 200 records.

---

### Q33. When would you use Bulk API vs REST/Composite? [Basic]

- < ~2,000 records → REST/Composite (simpler, synchronous result).
- Thousands to millions → Bulk API 2.0 (async, efficient on API calls).
- Rule of thumb from Salesforce: Bulk for > 2,000 records.

---

## F. SOAP / UI / GraphQL / Other APIs

### Q34. When is SOAP API still used? [Basic]

Legacy enterprise stacks with WSDL tooling (Java/.NET), Data Loader (can use SOAP or Bulk), strongly typed contracts via Enterprise WSDL, some features (e.g., `merge`, `convertLead`, `process` approval calls) historically easier in SOAP. Supports up to 200 records per create/update call.

---

### Q35. What is the UI API? [Intermediate]

REST API that returns **data + metadata shaped for UI**: record data respecting FLS & sharing, layouts, picklist values by record type, list views, actions. Used by Lightning/LWC wire adapters (`getRecord`, `getPicklistValues`) and by mobile/custom UIs that want to render Salesforce records "the Salesforce way". Endpoint `/services/data/vXX.X/ui-api/...`.

---

### Q36. What is the Salesforce GraphQL API? [Intermediate]

`POST /services/data/vXX.X/graphql` — query multiple objects/related records with exactly the fields needed in one request, built on UI API (respects FLS/sharing). LWC has the `lightning/uiGraphQLApi` wire adapter. Mutations support has been added in recent releases (check current status). Good for mobile/headless clients to reduce round-trips.

---

### Q37. Metadata API vs Tooling API. [Basic]

- **Metadata API**: deploy/retrieve metadata (package.xml, SFDX/CLI under the hood), file-based, async.
- **Tooling API**: fine-grained development tooling (ApexClass, ApexLog, code coverage, run tests, query metadata objects via SOQL). Used by IDEs.

---

## G. Connected Apps & External Client Apps

### Q38. What is a Connected App? [Basic]

A Salesforce configuration that lets an external application integrate via APIs using **OAuth 2.0 / OpenID Connect / SAML**. Defines consumer key (client_id) and secret, callback URL(s), OAuth scopes, allowed flows, certificate (for JWT), and policies (permitted users, IP relaxation, refresh token policy, session level).

**Tie to your experience:** Zoho Flow's Salesforce connection authenticates via OAuth through a connected app (Zoho's own or one you created) — know which user it runs as and what scopes it requested.

---

### Q39. What are External Client Apps (ECAs) and how do they differ? [Intermediate] *(newer)*

External Client Apps are the **next-generation replacement for Connected Apps** (introduced 2024, GA in 2025). Key differences:
- **Separation of concerns:** developer-controlled *settings* (OAuth config) vs admin-controlled *policies* stored as separate metadata — makes packaging and per-org policy changes cleaner.
- **2GP packaging friendly** & source-tracked metadata.
- **Closed by default / more secure defaults** — local to org unless explicitly packaged; secrets not exposed in metadata.
- Support modern OAuth flows (web server, JWT bearer, client credentials, refresh token, device etc.); some **legacy flows (e.g., username-password) are not supported**.
- Salesforce has been steering new development to ECAs and **restricting creation of new Connected Apps** in recent releases — check your org's current behavior.

Interview line: "For new integrations I'd create an External Client App; existing connected apps keep working."

---

### Q40. Important Connected App OAuth policies. [Intermediate]

- **Permitted Users:** "All users may self-authorize" vs "Admin approved users are pre-authorized" (profile/permission set assignment).
- **IP Relaxation:** Enforce IP restrictions / Relax with second factor / Relax IP restrictions.
- **Refresh Token Policy:** valid until revoked / immediately expire / expire if not used for N / expire after N.
- **Session Policies:** timeout value, High Assurance session required.
- **Require PKCE** for supported flows; **Require Secret for Web Server Flow**; **Require Secret for Refresh Token Flow**.
- **Client Credentials Flow – Run As user**.
- **Issue JWT-based access tokens** (newer option).

---

### Q41. What does "Admin approved users are pre-authorized" mean? [Intermediate]

Only users with profiles/permission sets explicitly assigned to the connected app can use it, and they **don't** see an approval/consent screen. Required for **JWT Bearer** (no interactive consent) and best practice for integration users.

---

## H. OAuth 2.0

### Q42. Explain OAuth 2.0 roles and tokens. [Basic]

- **Resource owner:** the user.
- **Client:** the app wanting access (Zoho Flow, MuleSoft).
- **Authorization server:** Salesforce login (`login.salesforce.com`, `test.salesforce.com`, or My Domain).
- **Resource server:** Salesforce APIs.
- **Tokens:** access token (short-lived bearer), refresh token (long-lived, gets new access tokens), ID token (OpenID Connect, user identity JWT), authorization code (one-time, web server flow).

OAuth is **authorization** (delegated access), OpenID Connect adds **authentication** (identity).

---

### Q43. Web Server (Authorization Code) flow + PKCE. [Intermediate]

```
User ─► Client ─► redirect to /services/oauth2/authorize?response_type=code&client_id=..&redirect_uri=..&code_challenge=..
User logs in & approves
SF ─► redirect_uri?code=XYZ
Client (server-side) ─► POST /services/oauth2/token  grant_type=authorization_code&code=XYZ&client_id&client_secret&redirect_uri&code_verifier
SF ─► { access_token, refresh_token, instance_url, id, issued_at, signature }
```
- For server-side apps that can keep a secret.
- **PKCE** (`code_challenge`/`code_verifier`) protects against code interception; recommended/required for public clients and supported by Salesforce.
- Returns refresh token if `refresh_token`/`offline_access` scope granted.
- Zoho's OAuth for our outbound Named Credential used this same pattern (Salesforce as the client).

---

### Q44. JWT Bearer flow. [Advanced]

Server-to-server **without user interaction**, using a certificate.

1. Create a certificate/private key; upload the **public cert** to the Connected App/ECA ("Use digital signatures").
2. Pre-authorize the integration user (admin approved + profile/permission set).
3. Client builds JWT: header `{"alg":"RS256"}`, claims `iss` = consumer key, `sub` = username, `aud` = `https://login.salesforce.com` (or test/My Domain), `exp` = within 3 minutes.
4. Signs with private key; `POST /services/oauth2/token` `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=<jwt>`.
5. Receives access token (**no refresh token** — just mint a new JWT when needed).

Used by: CI/CD (SFDX `sf org login jwt`), MuleSoft, backend services. Apex can also *mint* JWTs for outbound calls via `Auth.JWT` + `Auth.JWS` + `Auth.JWTBearerTokenExchange`.

---

### Q45. Client Credentials flow. [Intermediate]

Machine-to-machine: client sends `client_id` + `client_secret` (`grant_type=client_credentials`) to the My Domain token endpoint; gets an access token for the **"Run As" user** configured in the Connected App. No refresh token, no user interaction. Simpler than JWT (no cert), but the secret must be protected. Must call the **My Domain** token URL, not login.salesforce.com.

---

### Q46. Username-Password flow – why discouraged? [Intermediate]

Client sends username, password (+ security token) and client credentials directly. Problems: client handles user's password, no MFA, password changes break integrations, credential exposure. Salesforce discourages it; it's **disabled by default in newer orgs** (setting "Allow OAuth Username-Password Flows" in OAuth and OpenID Connect Settings) and not supported by External Client Apps. Replace with JWT Bearer or Client Credentials.

---

### Q47. Device flow. [Intermediate]

For input-constrained devices (smart TVs, CLI tools, IoT): device requests a code, displays a user code + verification URL; user authorizes on another device; device polls the token endpoint until approved. Salesforce supports it for connected apps with the flow enabled.

---

### Q48. Refresh Token flow. [Basic]

`POST /services/oauth2/token grant_type=refresh_token&refresh_token=...&client_id=...(&client_secret)` → new access token. Requires `refresh_token`/`offline_access` scope originally granted. Refresh token lifetime governed by Connected App refresh token policy. Clients should refresh on **401 INVALID_SESSION_ID** and retry once.

---

### Q49. User-Agent (implicit) flow – status. [Intermediate]

Token returned in the URL fragment to browser apps — considered insecure by modern OAuth best practices. Salesforce has a setting to block it and recommends Web Server flow with PKCE instead. Treat as legacy.

---

### Q50. Which flow for which scenario? (decision table) [Intermediate]

| Scenario | Flow |
|---|---|
| Web app acting on behalf of a logged-in user | Web Server (+PKCE) |
| SPA/mobile app | Web Server + PKCE (public client) |
| Server-to-server, no user, cert available | JWT Bearer |
| Server-to-server, simple secret | Client Credentials |
| CI/CD pipeline | JWT Bearer |
| CLI/TV/IoT | Device flow |
| Keep session alive | Refresh Token |
| Legacy script with password | Username-Password (**avoid**) |
| Zoho Flow → Salesforce | Web Server flow via the iPaaS connector, consented by an integration user (refresh token stored by Zoho) |

---

### Q51. What are OAuth scopes? Common Salesforce scopes. [Basic]

Scopes limit what a token can do:
- `api` – access REST/SOAP APIs
- `refresh_token` / `offline_access` – obtain refresh tokens
- `full` – everything the user can access (includes api + refresh; avoid when possible)
- `web` – use token in web (Visualforce/UI) contexts
- `openid`, `id`, `profile`, `email`, `address`, `phone` – identity
- `chatter_api`, `custom_permissions`, `visualforce`, `content`, `wave_api`/`eclair_api` (Analytics)
- Data Cloud scopes such as `cdp_ingest_api`, `cdp_query_api`, `cdp_profile_api`
- `sfap_api` – Salesforce platform AI APIs (newer)

Principle: request the **minimum** scopes needed.

---

### Q52. Access token vs refresh token vs ID token. [Basic]

- **Access token:** used in `Authorization: Bearer`; expires with session timeout policy (e.g., 2 hours of inactivity by default settings).
- **Refresh token:** exchange for new access tokens; long-lived; must be stored securely.
- **ID token:** signed JWT with user identity claims (OpenID Connect); not for API authorization.

---

### Q53. How do you revoke tokens? [Basic]

`POST /services/oauth2/revoke token=<access or refresh token>`; or Setup → Connected Apps OAuth Usage → Revoke; or user's personal settings → Connected Apps; freezing/deactivating the user also blocks access.

---

### Q54. OAuth vs Session ID – why not pass session IDs around? [Intermediate]

`UserInfo.getSessionId()` from Apex in some contexts (Lightning, async) is not API-enabled or is null; it's a security risk to send session IDs to external systems (full user access, no scopes). Use Named Credentials / OAuth tokens with scopes instead. Salesforce also restricts session ID usage in Lightning contexts.

---

## I. Network Security

### Q55. IP restrictions – profile login IP ranges vs Trusted IPs vs Connected App IP relaxation. [Intermediate]

| Setting | Effect |
|---|---|
| **Profile Login IP Ranges** | Users of that profile can **only** log in from those IPs (hard restriction) |
| **Network Access – Trusted IP Ranges** | Org-wide: logins from these IPs skip identity verification (activation challenge); not a restriction |
| **Connected App IP Relaxation** | Whether OAuth token use via that app enforces/relaxes profile IP restrictions |
| **Connected App "Trusted IP Range for OAuth Web Server flow"** | Restrict which IPs can use the app |

For the integration user: set Profile Login IP Ranges to the middleware's static egress IPs (Zoho publishes IP ranges for its services; MuleSoft CloudHub supports static IPs).

---

### Q56. How do you lock down an inbound integration end-to-end? [Advanced]

1. Dedicated integration user (Integration license, API Only).
2. Permission set granting only required objects/fields + Apex class access.
3. Connected App/ECA: admin pre-authorized, minimal scopes, refresh token policy, IP enforcement.
4. Login IP ranges for the integration profile.
5. Prefer JWT/Client Credentials over passwords; rotate certs/secrets.
6. Apex REST: validate inputs, enforce user mode where appropriate, limit payload sizes.
7. Monitor: Login History, Event Monitoring (API events), Integration logs.
8. Optional mTLS (port 8443) for high-security partners.

---

### Q57. How do you expose an endpoint to an unauthenticated caller (webhook)? [Advanced]

Salesforce APIs require OAuth. For a provider that can only send unauthenticated webhooks:
- **Salesforce Site (Experience Cloud/Force.com Site) + Apex REST**: `https://<site-domain>/services/apexrest/...` runs as the **Site Guest User** — lock down guest user permissions heavily, validate an HMAC signature/shared secret on every request.
- Or put **middleware** in front that receives the webhook and calls Salesforce with OAuth (preferred).

---

### Q58. How do you validate webhook signatures (HMAC)? [Advanced]

```apex
String secret = Webhook_Config__mdt.getInstance('Zoho').Secret__c; // ideally protected CMDT in a package, or Named Credential param
Blob mac = Crypto.generateMac('HmacSHA256', RestContext.request.requestBody, Blob.valueOf(secret));
String expected = EncodingUtil.base64Encode(mac);
String received = RestContext.request.headers.get('X-Signature');
if (received == null || expected != received) {
    RestContext.response.statusCode = 401;
    return;
}
```
Also check a timestamp header to prevent replay attacks (reject if older than 5 minutes).

---

*Next: [04-Event-Driven-Integration.md](04-Event-Driven-Integration.md)*
