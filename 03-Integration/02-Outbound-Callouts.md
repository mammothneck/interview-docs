# 02 – Outbound Callouts (Salesforce → External Systems)

> Focus: Apex HTTP callouts, Named Credentials (new vs legacy), limits, async callouts, Continuation, JSON handling, External Services, certificates/mTLS.
> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

---

## Table of Contents

**A. HTTP Classes**
- Q1. Which Apex classes are used for HTTP callouts?
- Q2. Write a basic GET callout.
- Q3. Write a POST callout with JSON body and headers.
- Q4. Important `HttpRequest` methods.
- Q5. Important `HttpResponse` methods.
- Q6. Which HTTP methods does Apex support? What about PATCH?
- Q7. How do you handle non-2xx status codes properly?
- Q8. How do you send/receive binary data (PDFs, files)?
- Q9. How do you build query strings safely?
- Q10. How do you structure callout code (service layer pattern)?

**B. Named Credentials & Auth**
- Q11. What is a Named Credential?
- Q12. Explain the new Named Credential model (External Credential, principals, permission sets).
- Q13. Legacy vs new Named Credentials – differences.
- Q14. Which authentication protocols are supported by External Credentials?
- Q15. Step-by-step: configure a Named Credential for an OAuth 2.0 API (e.g., Zoho Books).
- Q16. What is an Auth. Provider and when is it needed?
- Q17. Named Principal vs Per-User principal.
- Q18. How do you add custom headers / API keys with Named Credentials?
- Q19. What is `$Credential` merge field syntax?
- Q20. Why is a Remote Site Setting not needed with a Named Credential?
- Q21. What is a Remote Site Setting? When is it still required?
- Q22. Common Named Credential errors and fixes.
- Q23. How do you handle different endpoints per environment (sandbox vs prod)?
- Q24. How are OAuth tokens refreshed with Named Credentials?

**C. Limits & Timeouts**
- Q25. What are the callout governor limits?
- Q26. How do you set a timeout? What is the default?
- Q27. What happens if the external system is slow?
- Q28. Request/response size limits?

**D. Callouts from Triggers & After DML**
- Q29. Why can't you make a callout directly from a trigger?
- Q30. How do you make callouts from trigger context?
- Q31. @future(callout=true) – limitations.
- Q32. Queueable with Database.AllowsCallouts – full example.
- Q33. Explain "You have uncommitted work pending. Please commit or rollback before calling out".
- Q34. How do you avoid it? Patterns.
- Q35. Can you make callouts from Batch Apex? Limits?
- Q36. Can you make callouts from Flow?
- Q37. Can you make callouts from a Schedulable class?
- Q38. Can a Platform Event trigger make callouts?

**E. Continuation**
- Q39. What is Continuation and why use it?
- Q40. Write a Continuation for LWC.
- Q41. Continuation limits.

**F. JSON**
- Q42. JSON.serialize vs JSON.serializePretty – options.
- Q43. JSON.deserialize vs deserializeStrict vs deserializeUntyped.
- Q44. How do you handle JSON keys that are Apex reserved words?
- Q45. When would you use JSONParser / JSONGenerator?
- Q46. How do you design wrapper (DTO) classes? Tools?
- Q47. How do you handle dates/datetimes in JSON?
- Q48. How do you handle dynamic/unknown JSON structure?
- Q49. Null handling in serialization.

**G. External Services & Flow**
- Q50. What are External Services?
- Q51. External Services vs hand-written Apex callouts.
- Q52. What is the Flow HTTP Callout action?

**H. Certificates & Mutual TLS**
- Q53. How do certificates work in Salesforce callouts?
- Q54. What is mutual TLS (two-way SSL)? Outbound vs inbound.
- Q55. Self-signed vs CA-signed certificates – when each?
- Q56. What happens when a certificate expires?

**I. Misc / Advanced**
- Q57. How do you call a SOAP service from Apex (WSDL2Apex)?
- Q58. How do you paginate an external API from Apex?
- Q59. How do you cache external responses?
- Q60. How do you handle 429 rate limiting outbound?
- Q61. How do you make a callout from LWC directly vs via Apex?

---

## A. HTTP Classes

### Q1. Which Apex classes are used for HTTP callouts? [Basic]

| Class | Role |
|---|---|
| `HttpRequest` | Builds the request: endpoint, method, headers, body, timeout |
| `Http` | Sends the request: `new Http().send(req)` |
| `HttpResponse` | Holds the response: status code, body, headers |

Supporting: `JSON`, `EncodingUtil` (URL encode, base64), `Crypto` (HMAC signatures), `Dom.Document`/`XmlStreamReader` (XML).

---

### Q2. Write a basic GET callout. [Basic]

```apex
public with sharing class ZohoContactService {
    public static String getContact(String zohoContactId) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_Books/books/v3/contacts/' + EncodingUtil.urlEncode(zohoContactId, 'UTF-8'));
        req.setMethod('GET');
        req.setHeader('Accept', 'application/json');
        req.setTimeout(20000); // 20s

        HttpResponse res = new Http().send(req);
        if (res.getStatusCode() == 200) {
            return res.getBody();
        }
        throw new CalloutException('Zoho GET failed: ' + res.getStatusCode() + ' ' + res.getBody());
    }
}
```
(Organization ID for Zoho Books is passed as a query parameter or header per their API — can be stored in Custom Metadata.)

---

### Q3. Write a POST callout with JSON body and headers. [Basic]

```apex
public with sharing class ZohoInvoiceService {
    public class InvoiceRequest {
        public String customer_id;
        public String reference_number;
        public List<LineItem> line_items = new List<LineItem>();
    }
    public class LineItem {
        public String name; public Decimal rate; public Decimal quantity;
    }

    public static HttpResponse createInvoice(InvoiceRequest body) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:Zoho_Books/books/v3/invoices');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('X-Correlation-Id', UUID.randomUUID().toString());
        req.setBody(JSON.serialize(body, true)); // suppress nulls
        req.setTimeout(30000);
        return new Http().send(req);
    }
}
```

---

### Q4. Important `HttpRequest` methods. [Basic]

- `setEndpoint(String)` – full URL or `callout:NamedCredential/path`
- `setMethod(String)` – GET, POST, PUT, PATCH, DELETE, HEAD…
- `setHeader(key, value)` / `getHeader(key)`
- `setBody(String)`, `setBodyAsBlob(Blob)`, `setBodyDocument(Dom.Document)`
- `setTimeout(Integer ms)` – 1 to 120,000 ms
- `setCompressed(Boolean)` – gzip request body
- `setClientCertificateName(String)` – mutual TLS cert from Certificate and Key Management

---

### Q5. Important `HttpResponse` methods. [Basic]

- `getStatusCode()` (Integer), `getStatus()` (e.g., "OK")
- `getBody()`, `getBodyAsBlob()`, `getBodyDocument()`, `getXmlStreamReader()`
- `getHeader(key)`, `getHeaderKeys()`
- In tests (mocks): `setStatusCode`, `setBody`, `setHeader`, `setStatus`.

---

### Q6. Which HTTP methods does Apex support? What about PATCH? [Intermediate]

GET, POST, PUT, PATCH, DELETE, HEAD, TRACE. PATCH is supported in `HttpRequest`. Some older endpoints/proxies don't accept PATCH; the common workaround is POST with `X-HTTP-Method-Override: PATCH` (Salesforce's own REST API accepts `?_HttpMethod=PATCH` too).

---

### Q7. How do you handle non-2xx status codes properly? [Intermediate]

`Http.send()` **does not throw** on 4xx/5xx — you must check `getStatusCode()`. It throws `CalloutException` only for transport problems (timeout, DNS, SSL, endpoint not authorized).

```apex
try {
    HttpResponse res = new Http().send(req);
    Integer sc = res.getStatusCode();
    if (sc >= 200 && sc < 300) {
        // success
    } else if (sc == 429 || sc >= 500) {
        IntegrationLogger.logRetryable(req, res);   // transient
    } else {
        IntegrationLogger.logPermanent(req, res);   // 4xx business/validation
    }
} catch (CalloutException e) {
    IntegrationLogger.logRetryable(req, e);         // timeout / network
}
```

**Follow-up:** "Zoho returns 200 with an error `code` in body?" → Some APIs (Zoho Books returns `"code": 0` for success) need body-level checks too.

---

### Q8. How do you send/receive binary data (PDFs, files)? [Intermediate]

```apex
// Download invoice PDF from Zoho and attach to Opportunity
HttpRequest req = new HttpRequest();
req.setEndpoint('callout:Zoho_Books/books/v3/invoices/' + invId + '?accept=pdf');
req.setMethod('GET');
HttpResponse res = new Http().send(req);
Blob pdf = res.getBodyAsBlob();

ContentVersion cv = new ContentVersion(
    Title = 'Invoice ' + invNumber, PathOnClient = invNumber + '.pdf',
    VersionData = pdf, FirstPublishLocationId = oppId);
insert cv; // DML after callout is fine
```
Upload: `setBodyAsBlob(blob)` with proper `Content-Type`; multipart/form-data requires manually building the boundary body (base64 tricks) — a frequent pain point. Watch heap limits (6MB sync / 12MB async).

---

### Q9. How do you build query strings safely? [Basic]

URL-encode each parameter value:
```apex
String q = 'email=' + EncodingUtil.urlEncode(email, 'UTF-8') + '&page=' + page;
req.setEndpoint('callout:Zoho_Books/books/v3/contacts?' + q);
```
Prevents broken URLs and injection of extra params.

---

### Q10. How do you structure callout code (service layer pattern)? [Intermediate]

```
Trigger → Handler → Queueable (async)
                       │
                       ▼
             ZohoInvoiceService (business mapping)
                       │
                       ▼
             ZohoApiClient (generic HTTP: auth via NC, retries, logging)
                       │
                       ▼
             IntegrationLogger (buffered logs)
```
- **Client class**: one place to build requests, set timeouts, handle common errors, log.
- **Service class**: maps SObjects ↔ DTOs.
- **DTO classes**: request/response wrappers.
- Config (org ID, base paths, feature toggles) in **Custom Metadata**.
- Makes mocking easy and keeps triggers thin.

---

## B. Named Credentials & Auth

### Q11. What is a Named Credential? [Basic]

A metadata record that stores the **endpoint URL** and (via External Credential) the **authentication** for a callout. Apex references it with `callout:Name`. Benefits:
- No hardcoded URLs/secrets in code.
- Salesforce handles auth headers and OAuth token refresh.
- No Remote Site Setting needed.
- Deployable metadata; secrets are not exported/deployed (must be entered per org).
- Different values per sandbox/prod without code changes.

---

### Q12. Explain the new Named Credential model (External Credential, principals, permission sets). [Intermediate]

Introduced in Winter '23, the model separates *where* from *how*:

```
 Named Credential  ───────►  External Credential  ───────►  Principal(s)
 (URL + callout options)     (auth protocol: OAuth,         (Named Principal or Per-User;
  callout:Zoho_Books          Custom, Basic, JWT, AWS SigV4)  holds auth parameters/tokens)
                                                                  │
                                                                  ▼
                                                  Permission Set → "External Credential
                                                  Principal Access" → assigned to users
```

- **Named Credential**: URL, "Generate Authorization Header", "Allow Formulas in HTTP Header/Body", client certificate, network (private connect) options; references one External Credential.
- **External Credential**: authentication protocol + principals + custom headers. One External Credential can be reused by multiple Named Credentials.
- **Principal**: Named Principal (shared identity) or Per User Principal. Each has a sequence number (priority if a user has access to multiple).
- **Permission Set (or Profile) mapping**: users (including the integration/automated-process user that runs the code) must be granted the principal via *External Credential Principal Access*. In recent releases users also need access to the **User External Credentials** object.

**Gotcha:** "Callout works for admin but fails for the integration user / in a Queueable / Platform Event trigger" → the running user lacks the principal permission set.

---

### Q13. Legacy vs new Named Credentials – differences. [Intermediate]

| | Legacy Named Credential | New model |
|---|---|---|
| Structure | URL + auth in one record | Named Credential + External Credential + principals |
| Access control | Anyone running Apex could use it (per-user had user settings) | Explicit via permission sets |
| Reuse auth across endpoints | No | Yes |
| Protocols | Password, OAuth 2.0 (via Auth Provider), JWT, JWT Token Exchange, AWS SigV4 | OAuth 2.0 (browser flow, client credentials, JWT bearer), Basic, Custom, JWT, AWS SigV4 (and more added over releases) |
| Custom headers | Limited | First-class custom headers with formulas |
| Status | **Legacy – Salesforce recommends migrating; slated for retirement** | Current |

---

### Q14. Which authentication protocols are supported by External Credentials? [Intermediate]

- **OAuth 2.0** – Browser Flow (authorization code via an Auth. Provider), Client Credentials (with client secret or JWT assertion), JWT Bearer
- **Basic Authentication** (username/password)
- **Custom** – any scheme via custom headers & formula parameters (API keys, HMAC-ish tokens)
- **JWT** (Salesforce mints a signed JWT)
- **AWS Signature Version 4** (incl. STS/IAM Roles Anywhere options)
- **No Authentication**

(The list has grown release by release; always check the current help docs.)

---

### Q15. Step-by-step: configure a Named Credential for an OAuth 2.0 API (e.g., Zoho Books). [Intermediate]

1. **Register a client** in the provider (Zoho API Console → Server-based app) with redirect URI = Salesforce Auth. Provider callback URL (`https://<my-domain>.my.salesforce.com/services/authcallback/<provider_name>`).
2. **Auth. Provider** (Setup → Auth. Providers → type **Open ID Connect** for generic OAuth providers): consumer key/secret, authorize endpoint (`https://accounts.zoho.<dc>/oauth/v2/auth`), token endpoint (`https://accounts.zoho.<dc>/oauth/v2/token`), default scopes (`ZohoBooks.fullaccess.all` or narrower, plus offline access as required by provider).
3. **External Credential**: protocol OAuth 2.0, flow type Browser Flow, select the Auth. Provider, scopes.
4. **Principal**: Named Principal → *Authenticate* (completes OAuth consent; stores access + refresh token).
5. **Named Credential**: URL `https://www.zohoapis.<dc>/`, External Credential = above, Generate Authorization Header ✔.
6. **Permission set** with External Credential Principal Access → assign to integration/running users.
7. Code: `req.setEndpoint('callout:Zoho_Books/books/v3/invoices?organization_id=' + orgId);`

**Zoho-specific nuance:** Zoho is multi-data-center (`.com`, `.in`, `.eu`, `.com.au`…): accounts URL, API URL and the token must all match the org's DC. Zoho's docs show the header as `Authorization: Zoho-oauthtoken <token>` rather than `Bearer <token>`. If the auto-generated `Bearer` header is rejected, untick "Generate Authorization Header" and supply the header yourself via a custom header/formula — be ready to explain whichever approach your project used.

**Tie to your experience:** Explain exactly which flow you used, the DC, the scopes, and that token refresh was handled by Salesforce.

---

### Q16. What is an Auth. Provider and when is it needed? [Intermediate]

An Auth. Provider configures an external identity provider (Salesforce, Google, Facebook, Microsoft, OpenID Connect, custom via Apex `Auth.AuthProviderPluginClass`). For callouts, it's needed in the **OAuth 2.0 Browser Flow** (authorization code) so Salesforce can obtain/refresh tokens. A **custom Auth Provider plugin** (Apex) is used when the provider deviates from the standard (e.g., non-standard token response).

---

### Q17. Named Principal vs Per-User principal. [Intermediate]

- **Named Principal**: one shared credential for everyone mapped through the permission set — system integrations like Zoho sync.
- **Per User**: each user authenticates individually (prompted via the "External Credentials" section in their personal settings or an OAuth flow) – used when actions must be attributed to the user in the external system.

---

### Q18. How do you add custom headers / API keys with Named Credentials? [Intermediate]

In the new model, add **Custom Headers** on the External Credential (or Named Credential) — e.g., `x-api-key: {!$Credential.Zoho_EC.apiKey}` where `apiKey` is an authentication parameter on the principal (secret is stored encrypted, not visible in code). Enable "Allow Formulas in HTTP Header" on the Named Credential if using formulas in Apex-set headers.

---

### Q19. What is `$Credential` merge field syntax? [Advanced]

Formula references to credential values usable in headers/body when allowed:
- New model: `{!$Credential.ExternalCredentialName.ParameterName}` – references an authentication parameter stored on the principal (e.g., an API key). Exact available tokens depend on the protocol; check the docs for your release.
- Legacy: `{!$Credential.UserName}`, `{!$Credential.Password}`, `{!$Credential.OAuthToken}`.

```apex
// Legacy-style example (Basic auth in body for SOAP login)
req.setBody('<user>{!$Credential.UserName}</user><pwd>{!$Credential.Password}</pwd>');
```
Requires "Allow Merge Fields in HTTP Body/Header". The secret is substituted at send time and never visible to Apex.

---

### Q20. Why is a Remote Site Setting not needed with a Named Credential? [Basic]

The Named Credential's URL itself acts as the authorized endpoint. Salesforce only allows callouts to endpoints registered via Remote Site Settings, Named Credentials, or (for LWC/browser) CSP Trusted Sites.

---

### Q21. What is a Remote Site Setting? When is it still required? [Basic]

A whitelist entry (Setup → Remote Site Settings) authorizing Apex callouts to a URL. Required when you call an endpoint with a **hardcoded URL** (not `callout:`). Without it: `System.CalloutException: Unauthorized endpoint, please check Setup->Security->Remote site settings`. Prefer Named Credentials; Remote Site is legacy-style for auth-less public endpoints. (Also: CSP Trusted Sites are for browser-side calls from LWC, a different thing.)

---

### Q22. Common Named Credential errors and fixes. [Intermediate]

| Error | Cause / Fix |
|---|---|
| `We couldn't access the credential(s). You might not have the required permissions...` | Running user lacks External Credential principal access (permission set) or User External Credential object access |
| `Unauthorized endpoint` | Typo in `callout:Name` or using full URL without Remote Site |
| 401 from target | Principal not authenticated / token revoked / wrong scopes / wrong data center |
| `invalid_grant` on refresh | Refresh token revoked/expired; re-authenticate principal |
| Works in prod, fails in sandbox | After sandbox refresh, secrets/tokens are not copied — re-authenticate; endpoint should point to sandbox target |

---

### Q23. How do you handle different endpoints per environment (sandbox vs prod)? [Intermediate]

Named Credential URL differs per org (edit after deployment/refresh). Code stays `callout:Zoho_Books`. Org-specific IDs (Zoho organization_id) in Custom Metadata with per-environment records or a Custom Setting. Post-refresh script (`SandboxPostCopy` interface) can reset config/disable integrations so sandboxes don't hit production APIs.

```apex
global class PostRefresh implements SandboxPostCopy {
    global void runApexClass(SandboxContext ctx) {
        Integration_Settings__c s = Integration_Settings__c.getOrgDefaults();
        s.Zoho_Sync_Enabled__c = false;
        upsert s;
    }
}
```

---

### Q24. How are OAuth tokens refreshed with Named Credentials? [Intermediate]

For OAuth 2.0 (browser flow with refresh token, or client credentials), Salesforce stores tokens and automatically refreshes the access token when the target returns **401** and retries the callout once (browser flow); client-credentials flows re-request a token. You don't write refresh code. If you manage tokens manually (no NC support), store them in Protected Custom Metadata/Custom Settings or encrypted fields and implement refresh-on-401 logic (see Scenario file).

---

## C. Limits & Timeouts

### Q25. What are the callout governor limits? [Basic]

| Limit | Value |
|---|---|
| Callouts per transaction | **100** |
| Default timeout per callout | **10 seconds** |
| Max timeout per callout | **120 seconds** |
| Max cumulative callout time per transaction | **120 seconds** |
| Max request/response size | **6 MB sync / 12 MB async** (heap) |
| @future calls per transaction | 50 |
| Queueable jobs enqueued per sync transaction | 50 (1 from an async transaction) |

---

### Q26. How do you set a timeout? What is the default? [Basic]

`req.setTimeout(milliseconds)` — 1 to 120,000. Default 10,000 ms (10s). Timeout exceptions: `System.CalloutException: Read timed out`.

---

### Q27. What happens if the external system is slow? [Intermediate]

Sync: user waits until timeout; a timeout throws `CalloutException` (catchable). Remaining cumulative callout time shrinks. Solutions: async processing, Continuation for UI, caching, set a reasonable timeout with fallback message, circuit breaker if repeatedly slow.

---

### Q28. Request/response size limits? [Intermediate]

Effectively bounded by heap: 6 MB synchronous, 12 MB asynchronous. For larger payloads: paginate, request compressed/limited fields, or offload to middleware. Continuation has its own (smaller) per-response limit — check current docs.

---

## D. Callouts from Triggers & After DML

### Q29. Why can't you make a callout directly from a trigger? [Basic]

Triggers run inside the DML transaction holding **database locks**; a slow external call would hold locks and the transaction open. Salesforce blocks it: `System.CalloutException: Callout from triggers are currently not supported.` Also the record isn't committed yet, so the external system might act on data that later rolls back.

---

### Q30. How do you make callouts from trigger context? [Basic]

Hand off to async processing that runs after commit:
- `@future(callout=true)`
- `System.enqueueJob(new MyQueueable())` where the class implements `Database.AllowsCallouts`
- Publish a Platform Event (Publish After Commit) → subscriber trigger enqueues Queueable
- Record-triggered Flow with **Run Asynchronously** path calling an HTTP Callout action/invocable Apex

Async jobs only run if the transaction commits — natural guarantee that you don't send data for rolled-back records.

---

### Q31. @future(callout=true) – limitations. [Intermediate]

- Only primitive parameters (or collections of primitives) — pass IDs, re-query inside.
- No chaining (`@future` can't call `@future`).
- Can't be called from Batch Apex (`Future method cannot be called from a future or batch method`).
- No job ID to monitor (except via AsyncApexJob query).
- 50 per transaction; order of execution not guaranteed.
- Must be `static void`.

```apex
public class ZohoFutureSync {
    @future(callout=true)
    public static void syncAccounts(Set<Id> accountIds) {
        List<Account> accs = [SELECT Id, Name, BillingCity FROM Account WHERE Id IN :accountIds];
        // build payload & callout
    }
}
```

---

### Q32. Queueable with Database.AllowsCallouts – full example. [Intermediate]

```apex
public with sharing class ZohoContactSyncQueueable implements Queueable, Database.AllowsCallouts {
    private final List<Id> contactIds;
    public ZohoContactSyncQueueable(List<Id> contactIds) { this.contactIds = contactIds; }

    public void execute(QueueableContext ctx) {
        List<Contact> toUpdate = new List<Contact>();
        List<Integration_Log__c> logs = new List<Integration_Log__c>();
        // Process up to 100 callouts; remainder chained
        List<Id> batch = new List<Id>();
        List<Id> remaining = new List<Id>();
        for (Integer i = 0; i < contactIds.size(); i++) {
            if (i < 90) batch.add(contactIds[i]); else remaining.add(contactIds[i]);
        }
        for (Contact c : [SELECT Id, FirstName, LastName, Email, Zoho_Contact_Id__c
                          FROM Contact WHERE Id IN :batch]) {
            HttpRequest req = ZohoApiClient.buildContactRequest(c);
            try {
                HttpResponse res = new Http().send(req);
                if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                    Map<String, Object> contact = (Map<String, Object>) body.get('contact');
                    toUpdate.add(new Contact(Id = c.Id,
                        Zoho_Contact_Id__c = (String) contact.get('contact_id'),
                        Sync_Status__c = 'Synced'));
                } else {
                    toUpdate.add(new Contact(Id = c.Id, Sync_Status__c = 'Failed'));
                }
                logs.add(IntegrationLogger.build('Outbound', 'UpsertContact', c.Id, req, res));
            } catch (CalloutException e) {
                toUpdate.add(new Contact(Id = c.Id, Sync_Status__c = 'Failed'));
                logs.add(IntegrationLogger.build('Outbound', 'UpsertContact', c.Id, req, e));
            }
        }
        // DML only AFTER all callouts
        IntegrationContext.skipOutboundSync = true; // don't re-trigger sync on our own update
        update toUpdate;
        insert logs;
        if (!remaining.isEmpty()) System.enqueueJob(new ZohoContactSyncQueueable(remaining));
    }
}
```

**Follow-ups:** "Max chain depth?" – No limit in production (Dev/Trial orgs limit depth to 5); `AsyncOptions.MaximumQueueableStackDepth` can cap it. "Why 90 not 100?" – headroom for other callouts.

---

### Q33. Explain "You have uncommitted work pending. Please commit or rollback before calling out". [Intermediate]

Thrown when you perform DML (insert/update/delete/upsert) **before** a callout in the same transaction. Salesforce won't let a callout happen while the transaction has uncommitted database changes, because it can't guarantee consistency if the transaction later rolls back.

```apex
insert logRecord;                 // DML
HttpResponse r = new Http().send(req); // ❌ CalloutException: uncommitted work pending
```

---

### Q34. How do you avoid it? Patterns. [Intermediate]

1. **Order operations:** all callouts first, collect results, DML at the end.
2. **Split transactions:** do DML, then enqueue a Queueable for the callout (or vice versa).
3. **Buffer logs** in memory; insert after callouts. Or publish Platform Events.
4. In Batch Apex: each `execute` is its own transaction – callouts first, then DML within `execute`.
5. Since Spring '24 (API 60.0+), you can make callouts after rolling back to a savepoint **and releasing it** with `Database.releaseSavepoint(sp)` – niche, but a good "I keep up with releases" answer.

---

### Q35. Can you make callouts from Batch Apex? Limits? [Intermediate]

Yes, implement `Database.AllowsCallouts`. Each `execute()` is a separate transaction with its own 100-callout limit. Choose scope size so callouts per execute stay < 100 (e.g., scope 50 if 1 callout per record; or scope 200 if you send bulk payloads). Batch can't call `@future`, but it can enqueue **one** Queueable per `execute` (async-context limit).

```apex
global class ZohoReconcileBatch implements Database.Batchable<SObject>, Database.AllowsCallouts, Database.Stateful {
    global Integer failures = 0;
    global Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id, Zoho_Invoice_Id__c FROM Invoice__c WHERE Sync_Status__c = 'Failed']);
    }
    global void execute(Database.BatchableContext bc, List<Invoice__c> scope) { /* callouts then DML */ }
    global void finish(Database.BatchableContext bc) { /* notify */ }
}
// Database.executeBatch(new ZohoReconcileBatch(), 50);
```

---

### Q36. Can you make callouts from Flow? [Intermediate]

Yes:
- **HTTP Callout action** (Flow Builder creates an External Service from a sample request/response using a Named Credential).
- **External Services** registered actions.
- **Invocable Apex** (`@InvocableMethod(callout=true)` to declare it makes callouts).
In record-triggered flows, callouts must be in the **Run Asynchronously** path (or a scheduled path), not the immediate path.

---

### Q37. Can you make callouts from a Schedulable class? [Intermediate]

Not directly synchronously — callouts from `Schedulable.execute` aren't supported. Workaround: schedule → `Database.executeBatch` (with AllowsCallouts) or `System.enqueueJob` / `@future(callout=true)`.

---

### Q38. Can a Platform Event trigger make callouts? [Intermediate]

Not directly (it's a trigger). Enqueue a Queueable (with AllowsCallouts) from the platform event trigger. Note PE triggers run as the **Automated Process** user by default — configure `PlatformEventSubscriberConfig` to run as the integration user, and ensure that user has External Credential principal access.

---

## E. Continuation

### Q39. What is Continuation and why use it? [Advanced]

An asynchronous callout mechanism for **UI-initiated** long-running requests (Visualforce, Aura, LWC). The Apex method returns a `Continuation` object; the request thread is released while the external service processes; a callback method handles the response. Benefits: long callouts don't tie up a server thread or count against the concurrent long-running request limits; up to 120s timeout.

```
LWC ──► Apex (returns Continuation) ──► [thread released] ──► external
                                                                 │
LWC ◄── callback method (processes response) ◄──────────────────┘
```

---

### Q40. Write a Continuation for LWC. [Advanced]

```apex
public with sharing class InvoiceStatusController {
    @AuraEnabled(continuation=true cacheable=true)
    public static Object startRequest(String zohoInvoiceId) {
        Continuation con = new Continuation(40); // seconds
        con.continuationMethod = 'processResponse';
        HttpRequest req = new HttpRequest();
        req.setMethod('GET');
        req.setEndpoint('callout:Zoho_Books/books/v3/invoices/' + zohoInvoiceId);
        con.addHttpRequest(req);           // returns a label
        con.state = zohoInvoiceId;         // optional state
        return con;
    }

    @AuraEnabled(cacheable=true)
    public static Object processResponse(List<String> labels, Object state) {
        HttpResponse res = Continuation.getResponse(labels[0]);
        return res.getBody();
    }
}
```
```javascript
// LWC
import startRequest from '@salesforce/apexContinuation/InvoiceStatusController.startRequest';
```
Note the special import `@salesforce/apexContinuation/...`.

---

### Q41. Continuation limits. [Advanced]

- Up to **3** callouts (`addHttpRequest`) per Continuation, executed in parallel.
- Timeout up to **120 seconds**.
- Callback can chain another Continuation (limited chaining).
- Only from UI contexts (VF/Aura/LWC), not triggers/batch.
- Testing uses `Test.setContinuationResponse(label, res)` and `Test.invokeContinuationMethod(controller, con)`.

---

## F. JSON

### Q42. JSON.serialize vs JSON.serializePretty – options. [Basic]

- `JSON.serialize(obj)` – compact JSON.
- `JSON.serialize(obj, true)` – **suppress null** properties (`suppressApexObjectNulls`).
- `JSON.serializePretty(obj)` / `(obj, true)` – indented (debugging).
- SObjects serialize with an `attributes` block (`type`, `url`) — usually you serialize DTOs, not SObjects, for external APIs.

---

### Q43. JSON.deserialize vs deserializeStrict vs deserializeUntyped. [Intermediate]

| Method | Returns | Unknown fields | Use |
|---|---|---|---|
| `JSON.deserialize(json, Type)` | Typed object (cast) | Ignored | Known structure; tolerant |
| `JSON.deserializeStrict(json, Type)` | Typed object | **Throws** `JSONException` | Contract enforcement |
| `JSON.deserializeUntyped(json)` | `Object` → `Map<String,Object>` / `List<Object>` | n/a | Dynamic/unknown structure |

```apex
InvoiceResponse r = (InvoiceResponse) JSON.deserialize(res.getBody(), InvoiceResponse.class);

Map<String, Object> m = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
List<Object> items = (List<Object>) m.get('invoices');
for (Object o : items) {
    Map<String, Object> inv = (Map<String, Object>) o;
    String id = (String) inv.get('invoice_id');
    Decimal total = (Decimal) inv.get('total'); // numbers come back as Integer/Long/Decimal – cast carefully
}
```

**Gotcha:** Numbers in untyped maps may be Integer, Long, or Decimal — use `Decimal.valueOf(String.valueOf(x))` for safety.

---

### Q44. How do you handle JSON keys that are Apex reserved words? [Intermediate]

Keys like `"limit"`, `"desc"`, `"group"`, or keys with hyphens (`"line-items"`) can't be Apex property names. Options:
1. String-replace before deserialize: `body.replace('"limit":', '"limit_x":')` (and reverse when serializing). Simple but fragile.
2. `deserializeUntyped` and read via map.
3. `JSONParser` to read tokens manually.
4. `JSONGenerator` to write exact keys.

---

### Q45. When would you use JSONParser / JSONGenerator? [Advanced]

- **JSONParser**: streaming token-by-token parse; useful for huge payloads where you only need a few fields, reserved-word keys, or polymorphic structures.
- **JSONGenerator**: precise control of output (key names, ordering, nulls).

```apex
JSONParser p = JSON.createParser(res.getBody());
while (p.nextToken() != null) {
    if (p.getCurrentToken() == JSONToken.FIELD_NAME && p.getText() == 'invoice_id') {
        p.nextToken();
        ids.add(p.getText());
    }
}

JSONGenerator g = JSON.createGenerator(false);
g.writeStartObject();
g.writeStringField('customer_id', custId);
g.writeNumberField('limit', 50);
g.writeEndObject();
String body = g.getAsString();
```

---

### Q46. How do you design wrapper (DTO) classes? Tools? [Basic]

- Mirror the external JSON structure; nested classes for nested objects; `List<>` for arrays.
- Separate Request and Response DTOs.
- Keep mapping logic (DTO ↔ SObject) in a mapper class.
- Tools: "JSON2Apex" generators (community tools) to bootstrap classes; review generated code.

```apex
public class ZohoInvoiceResponse {
    public Integer code;
    public String message;
    public Invoice invoice;
    public class Invoice {
        public String invoice_id;
        public String invoice_number;
        public String status;
        public Decimal total;
        public Decimal balance;
        public String date_x; // "date" handled via replace
    }
}
```

---

### Q47. How do you handle dates/datetimes in JSON? [Intermediate]

- Apex `Date` serializes as `"2026-10-12"`, `Datetime` as ISO 8601 UTC (`"2026-10-12T10:15:00.000Z"`).
- Deserializing into `Date`/`Datetime` properties works for ISO formats; otherwise deserialize as `String` and parse (`Date.valueOf('2026-10-12')`, `Datetime.valueOfGmt('2026-10-12 10:15:00')`, or `(Datetime) JSON.deserialize('"' + s + '"', Datetime.class)`).
- Watch time zones (Zoho org time zone vs UTC).

---

### Q48. How do you handle dynamic/unknown JSON structure? [Intermediate]

`deserializeUntyped` and navigate maps defensively (`instanceof` checks). Custom fields in Zoho (`custom_fields` array with label/value) are a good example: iterate the array and map labels to Salesforce fields via Custom Metadata.

---

### Q49. Null handling in serialization. [Basic]

`JSON.serialize(obj, true)` omits null properties — important when the external API treats `null` as "clear this field" vs missing as "don't change". For PATCH-like semantics, suppress nulls.

---

## G. External Services & Flow

### Q50. What are External Services? [Intermediate]

Declarative registration of an external REST API from an **OpenAPI 2.0 or 3.0 schema** with a Named Credential. Salesforce generates:
- **Invocable actions** usable in Flow (and Einstein/Agentforce actions).
- **Apex classes** in the `ExternalService` namespace callable from Apex.

Good for admins/low-code. Limitations: schema size/complexity limits, not all OpenAPI constructs supported, less control over error handling.

---

### Q51. External Services vs hand-written Apex callouts. [Intermediate]

| | External Services | Apex callouts |
|---|---|---|
| Build effort | Low (schema import) | Higher |
| Users | Admins/Flow | Developers |
| Complex logic/retries | Limited | Full control |
| Bulk patterns | Weak | Strong |
| Testing | Flow tests/limited | Apex tests with mocks |
| Schema needed | Yes (OpenAPI) | No |

---

### Q52. What is the Flow HTTP Callout action? [Basic]

A Flow Builder feature (GA Winter '24) to create an outbound REST call without an OpenAPI spec: choose a Named Credential, method, path, and paste a sample JSON response; Salesforce generates an External Service with Apex-defined data types. Used in autolaunched/screen flows and async paths of record-triggered flows.

---

## H. Certificates & Mutual TLS

### Q53. How do certificates work in Salesforce callouts? [Intermediate]

- Salesforce validates the **server certificate** of the target against trusted CAs (one-way TLS). Self-signed server certs on the target fail unless trusted.
- **Certificate and Key Management** (Setup) stores your org's certificates (self-signed or CA-signed) used for: client certificates in mTLS, signing JWTs (JWT bearer flows), SAML, etc.
- In Apex: `req.setClientCertificateName('Zoho_Client_Cert')`, or set the certificate on the Named Credential.

---

### Q54. What is mutual TLS (two-way SSL)? Outbound vs inbound. [Advanced]

Both client and server present certificates.
- **Outbound (SF → external):** Salesforce presents a client certificate (from Certificate and Key Management) so the target trusts Salesforce. Configured on Named Credential or `setClientCertificateName`.
- **Inbound (external → SF):** upload the client's CA certificate under *Mutual Authentication Certificates*, assign the user permission **"Enforce SSL/TLS Mutual Authentication"** to the API user, and the client connects to port **8443** on the My Domain host.

---

### Q55. Self-signed vs CA-signed certificates – when each? [Intermediate]

Self-signed: when the partner explicitly trusts your cert (e.g., JWT bearer flow where you upload the cert to the connected app, or a partner who pins your cert). CA-signed: when the partner requires a trusted CA chain. Self-signed certs created in Salesforce are valid for 1 year by default; CA-signed validity depends on CA.

---

### Q56. What happens when a certificate expires? [Intermediate]

Callouts using it fail (TLS handshake / JWT signature rejected). Salesforce sends expiry notification emails to admins. Mitigation: track expiry dates, create the new cert ahead, update connected apps/partners, then switch Named Credential/code reference — zero-downtime rotation.

---

## I. Misc / Advanced

### Q57. How do you call a SOAP service from Apex (WSDL2Apex)? [Intermediate]

Setup → Apex Classes → **Generate from WSDL**: creates stub classes. Call the stub's port method; set `endpoint_x`, `timeout_x`, `inputHttpHeaders_x`, `clientCertName_x`. Limitations: not all WSDL features supported (e.g., some imports, RPC/encoded, multiple portTypes issues). Alternative: build the SOAP envelope manually with `HttpRequest` + `Dom.Document`. Test with `WebServiceMock` + `Test.setMock(WebServiceMock.class, ...)`.

---

### Q58. How do you paginate an external API from Apex? [Advanced]

Use the API's paging (`page` & `per_page`, `has_more_page` in Zoho's `page_context`) or cursors (`next` URL). In a Queueable: fetch one page, process, then **chain** the next Queueable with page+1 until `has_more_page = false`. Avoids heap and callout limits.

```apex
public class ZohoInvoicePullJob implements Queueable, Database.AllowsCallouts {
    Integer page;
    public ZohoInvoicePullJob(Integer page) { this.page = page; }
    public void execute(QueueableContext c) {
        HttpRequest req = new HttpRequest();
        req.setMethod('GET');
        req.setEndpoint('callout:Zoho_Books/books/v3/invoices?page=' + page + '&per_page=200&last_modified_time=' + since());
        HttpResponse res = new Http().send(req);
        Map<String,Object> body = (Map<String,Object>) JSON.deserializeUntyped(res.getBody());
        // upsert invoices...
        Map<String,Object> ctx = (Map<String,Object>) body.get('page_context');
        if ((Boolean) ctx.get('has_more_page')) System.enqueueJob(new ZohoInvoicePullJob(page + 1));
    }
    String since() { return '...'; }
}
```

---

### Q59. How do you cache external responses? [Intermediate]

**Platform Cache** (Org or Session partitions) for reference data (tax rates, item catalog) with TTL. Use `Cache.CacheBuilder` for read-through caching. Also `@AuraEnabled(cacheable=true)` caches on the client side for LWC. Never cache secrets in plain cache.

---

### Q60. How do you handle 429 rate limiting outbound? [Advanced]

- Read `Retry-After` header (if provided) → schedule retry (`System.enqueueJob(job, delayMinutes)` up to 10 min, or log with `Next_Retry_At__c`).
- Throttle: process in smaller chunks per Queueable with delays; keep a counter in Platform Cache per minute.
- Batch records into bulk endpoints to reduce call count.
- Zoho Books enforces per-minute and per-day limits by plan – design daily volumes accordingly.

---

### Q61. How do you make a callout from LWC directly vs via Apex? [Intermediate]

- **Directly (browser `fetch`)**: requires CSP Trusted Site + target CORS support; exposes calls to the browser; can't hide secrets. Rarely appropriate for authenticated APIs.
- **Via Apex** (`@AuraEnabled`): secrets stay server-side in Named Credentials; can log, transform, cache. Preferred.

---

*Next: [03-Inbound-APIs.md](03-Inbound-APIs.md)*
