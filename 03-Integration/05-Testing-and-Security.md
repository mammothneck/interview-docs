# 05 – Testing & Securing Integrations

> Focus: HttpCalloutMock family, multi-endpoint mocks, SOAP mocks, testing Apex REST, Platform Events & CDC tests, Continuation tests; securing integrations (integration user, Named Credentials, secrets, Protected Custom Metadata, encryption).
> Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**

---

## Table of Contents

**A. Callout Testing Fundamentals**
- Q1. Why can't tests make real callouts? What happens if you try?
- Q2. What is `HttpCalloutMock`? Basic example.
- Q3. How do you test error responses and exceptions (timeouts)?
- Q4. `StaticResourceCalloutMock` – when and how.
- Q5. `MultiStaticResourceCalloutMock` – when and how.
- Q6. Build a multi-endpoint mock (router) in Apex.
- Q7. How do you assert on the request that was sent?
- Q8. Testing async callouts (@future/Queueable/Batch).
- Q9. "Uncommitted work pending" in tests – how to avoid?
- Q10. How do you test chained Queueables with callouts?
- Q11. How do you test SOAP callouts (`WebServiceMock`)?
- Q12. How do you test a Continuation?
- Q13. Can you test Named Credential callouts? Any gotchas?
- Q14. How do you test retry logic and Finalizers?

**B. Testing Inbound APIs**
- Q15. How do you test an Apex REST service?
- Q16. Test with path & query parameters, headers.
- Q17. Test negative cases (bad JSON, 400/404/207).
- Q18. Testing as the integration user (`System.runAs`).

**C. Testing Events**
- Q19. How do you test Platform Event publishing and triggers?
- Q20. `Test.getEventBus().deliver()` vs `Test.stopTest()`.
- Q21. How do you test `EventBus.RetryableException` behavior?
- Q22. How do you simulate publish failures?
- Q23. How do you test Change Data Capture triggers?

**D. Test Design Best Practices**
- Q24. Structure of a good integration test class.
- Q25. Dependency injection / interfaces for callouts – why?
- Q26. Using `@TestSetup`, `Test.startTest/stopTest`, `Assert` class.
- Q27. What should you assert in integration tests?

**E. Securing Integrations**
- Q28. Principles of a secure Salesforce integration.
- Q29. Least-privilege integration user – how to configure.
- Q30. Why Named Credentials are the main secret-management tool.
- Q31. Where should you NOT store secrets?
- Q32. Protected Custom Metadata / Protected Custom Settings – what do they actually protect?
- Q33. If you must store a token yourself, how?
- Q34. How do you prevent secrets from leaking in debug logs?
- Q35. What is TLS and what does Salesforce require?
- Q36. Encryption at rest options: Shield Platform Encryption vs Classic Encrypted fields.
- Q37. Deterministic vs probabilistic encryption.
- Q38. The `Crypto` class – what can it do?
- Q39. How do you secure an inbound Apex REST endpoint in code?
- Q40. SOQL injection in integration endpoints.
- Q41. CRUD/FLS enforcement in integration code (USER_MODE, stripInaccessible).
- Q42. Monitoring & auditing integrations (Event Monitoring, Login History, Setup Audit Trail).
- Q43. How do you rotate secrets/certs without downtime?
- Q44. Sandbox security for integrations after refresh.
- Q45. Security review checklist for an integration.

---

## A. Callout Testing Fundamentals

### Q1. Why can't tests make real callouts? What happens if you try? [Basic]

Tests must be deterministic and not depend on external systems. Salesforce blocks real callouts in test context; without a mock, the test fails with:
`System.TypeException: Methods defined as TestMethod do not support Web service callouts` (or the callout is skipped and the test fails). You register mocks with `Test.setMock(...)`.

---

### Q2. What is `HttpCalloutMock`? Basic example. [Basic]

An interface with one method `HTTPResponse respond(HTTPRequest req)`. Salesforce routes every `Http.send()` in the test to your mock.

```apex
@IsTest
public class ZohoInvoiceMock implements HttpCalloutMock {
    private Integer statusCode; private String body;
    public ZohoInvoiceMock(Integer statusCode, String body) { this.statusCode = statusCode; this.body = body; }
    public HttpResponse respond(HttpRequest req) {
        HttpResponse res = new HttpResponse();
        res.setHeader('Content-Type', 'application/json');
        res.setStatusCode(statusCode);
        res.setBody(body);
        return res;
    }
}

@IsTest
private class ZohoInvoiceServiceTest {
    @IsTest
    static void createInvoice_success() {
        String body = '{"code":0,"message":"The invoice has been created.","invoice":{"invoice_id":"98200000001","status":"draft","total":1500}}';
        Test.setMock(HttpCalloutMock.class, new ZohoInvoiceMock(201, body));

        Test.startTest();
        HttpResponse res = ZohoInvoiceService.createInvoice(new ZohoInvoiceService.InvoiceRequest());
        Test.stopTest();

        Assert.areEqual(201, res.getStatusCode());
        Assert.isTrue(res.getBody().contains('98200000001'));
    }
}
```

---

### Q3. How do you test error responses and exceptions (timeouts)? [Intermediate]

- Return 4xx/5xx from the mock and assert your code logs/flags failure.
- **Throw from the mock** to simulate transport errors:

```apex
public class TimeoutMock implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest req) {
        CalloutException e = new CalloutException();
        e.setMessage('Read timed out');
        throw e;
    }
}
```
Then assert `Sync_Status__c = 'Failed'` and an `Integration_Log__c` with the error was created.

---

### Q4. `StaticResourceCalloutMock` – when and how. [Basic]

Use a JSON file saved as a Static Resource for the response body (good for large realistic payloads).

```apex
StaticResourceCalloutMock mock = new StaticResourceCalloutMock();
mock.setStaticResource('ZohoInvoiceListResponse'); // static resource name
mock.setStatusCode(200);
mock.setHeader('Content-Type', 'application/json');
Test.setMock(HttpCalloutMock.class, mock);
```
Limitation: same response for every callout.

---

### Q5. `MultiStaticResourceCalloutMock` – when and how. [Intermediate]

Different static resources per **endpoint** — for code that makes multiple different callouts in one test.

```apex
MultiStaticResourceCalloutMock multi = new MultiStaticResourceCalloutMock();
multi.setStaticResource('callout:Zoho_Books/books/v3/contacts', 'ZohoContactResponse');
multi.setStaticResource('callout:Zoho_Books/books/v3/invoices', 'ZohoInvoiceResponse');
multi.setStatusCode(200);
multi.setHeader('Content-Type', 'application/json');
Test.setMock(HttpCalloutMock.class, multi);
```
Gotcha: endpoint must match **exactly** (including query string), and status code is shared across all endpoints. For dynamic URLs (IDs, query params) a custom router mock is better.

---

### Q6. Build a multi-endpoint mock (router) in Apex. [Advanced]

```apex
@IsTest
public class MockRouter implements HttpCalloutMock {
    public class Route {
        public String method; public String urlContains; public Integer status; public String body;
        public Route(String m, String u, Integer s, String b) { method = m; urlContains = u; status = s; body = b; }
    }
    private List<Route> routes = new List<Route>();
    public List<HttpRequest> captured = new List<HttpRequest>();

    public MockRouter when(String method, String urlContains, Integer status, String body) {
        routes.add(new Route(method, urlContains, status, body));
        return this;
    }
    public HttpResponse respond(HttpRequest req) {
        captured.add(req);
        for (Route r : routes) {
            if (req.getMethod() == r.method && req.getEndpoint().contains(r.urlContains)) {
                HttpResponse res = new HttpResponse();
                res.setStatusCode(r.status);
                res.setBody(r.body);
                res.setHeader('Content-Type', 'application/json');
                return res;
            }
        }
        HttpResponse notFound = new HttpResponse();
        notFound.setStatusCode(404);
        notFound.setBody('{"message":"No mock route for ' + req.getMethod() + ' ' + req.getEndpoint() + '"}');
        return notFound;
    }
}

// Usage
MockRouter router = new MockRouter()
    .when('GET',  '/contacts?email=', 200, '{"code":0,"contacts":[]}')
    .when('POST', '/contacts',        201, '{"code":0,"contact":{"contact_id":"C1"}}')
    .when('POST', '/invoices',        201, '{"code":0,"invoice":{"invoice_id":"I1"}}');
Test.setMock(HttpCalloutMock.class, router);
```
Benefits: handles dynamic URLs, different methods, per-route status, captures requests for assertions. You can also make it **stateful** (return 500 first time, 200 second) to test retries.

---

### Q7. How do you assert on the request that was sent? [Intermediate]

Capture the `HttpRequest` inside the mock (instance list or static variable) and assert endpoint, method, headers, and body JSON:

```apex
HttpRequest sent = router.captured[0];
Assert.areEqual('POST', sent.getMethod());
Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(sent.getBody());
Assert.areEqual('OPP-0001', body.get('reference_number'));
Assert.isTrue(sent.getEndpoint().startsWith('callout:Zoho_Books'));
```
Note: a captured mock instance is accessible after `Test.stopTest()` because tests share static context... for async jobs use a **static** list on the mock class to be safe.

---

### Q8. Testing async callouts (@future/Queueable/Batch). [Intermediate]

Set the mock **before** the async job runs; async work executes synchronously at `Test.stopTest()`.

```apex
@IsTest
static void closedWonCreatesInvoice() {
    Opportunity opp = TestDataFactory.createOpportunity();   // DML before startTest
    Test.setMock(HttpCalloutMock.class, new ZohoInvoiceMock(201, '{"code":0,"invoice":{"invoice_id":"I1"}}'));

    Test.startTest();
    opp.StageName = 'Closed Won';
    update opp;            // trigger enqueues Queueable
    Test.stopTest();       // Queueable runs here, callout hits mock

    opp = [SELECT Zoho_Invoice_Id__c, Sync_Status__c FROM Opportunity WHERE Id = :opp.Id];
    Assert.areEqual('I1', opp.Zoho_Invoice_Id__c);
    Assert.areEqual('Synced', opp.Sync_Status__c);
}
```
Batch: only one `execute` runs in tests with scope ≤ the batch size you pass — keep test data ≤ scope.

---

### Q9. "Uncommitted work pending" in tests – how to avoid? [Intermediate]

Doing DML and then a **synchronous** callout in the same test transaction throws the same error as production. Pattern: perform setup DML in `@TestSetup` or **before** `Test.startTest()`, then make the callout **after** `Test.startTest()` — startTest begins a fresh context for limits and this pattern is the standard workaround. Async callouts (run at stopTest) don't hit this.

---

### Q10. How do you test chained Queueables with callouts? [Advanced]

In tests, a Queueable can't chain beyond one level (chaining from an executing test Queueable throws/ is skipped). Guard chaining with `if (!Test.isRunningTest())` sparingly, or better, design chaining via an injectable "enqueuer" and test each job's `execute` directly:

```apex
Test.startTest();
new ZohoInvoicePullJob(1).execute(null);   // call execute directly with mock set
Test.stopTest();
```
Then separately assert that the next job would be enqueued (e.g., by checking `[SELECT COUNT() FROM AsyncApexJob]` or an injected stub).

---

### Q11. How do you test SOAP callouts (`WebServiceMock`)? [Intermediate]

```apex
@IsTest
public class ErpSoapMock implements WebServiceMock {
    public void doInvoke(Object stub, Object request, Map<String, Object> response,
                         String endpoint, String soapAction, String requestName,
                         String responseNS, String responseName, String responseType) {
        ErpService.createOrderResponse_element resp = new ErpService.createOrderResponse_element();
        resp.result = 'ORD-1';
        response.put('response_x', resp);
    }
}
// Test.setMock(WebServiceMock.class, new ErpSoapMock());
```
WSDL2Apex-generated stubs call `WebServiceCallout.invoke`, which is intercepted by `WebServiceMock`.

---

### Q12. How do you test a Continuation? [Advanced]

```apex
@IsTest
static void continuationTest() {
    Continuation con = (Continuation) InvoiceStatusController.startRequest('I1');
    Map<String, HttpRequest> reqs = con.getRequests();
    Assert.areEqual(1, reqs.size());

    HttpResponse res = new HttpResponse();
    res.setStatusCode(200);
    res.setBody('{"invoice":{"status":"paid"}}');
    String label = new List<String>(reqs.keySet())[0];
    Test.setContinuationResponse(label, res);

    Object result = Test.invokeContinuationMethod(new InvoiceStatusController(), con);
    Assert.isTrue(String.valueOf(result).contains('paid'));
}
```

---

### Q13. Can you test Named Credential callouts? Any gotchas? [Intermediate]

Yes — the mock intercepts before any network/auth; the endpoint appears as `callout:Zoho_Books/...`. The Named Credential **metadata must exist** in the org running tests (deploy NC/External Credential metadata with the code). Auth tokens aren't needed in tests. Principal-permission issues won't surface in tests — test that in a sandbox (UAT) with the real running user.

---

### Q14. How do you test retry logic and Finalizers? [Advanced]

- Stateful mock: first call 503, second 200 → assert retry count and final status.
- Finalizer: enqueue a Queueable that throws; after `Test.stopTest()` the Finalizer runs; assert it logged and/or re-enqueued (in tests, the re-enqueued job won't run—assert via `AsyncApexJob` or a log record).
- Scheduled retry job: call the job's `execute` directly; assert records picked based on `Next_Retry_At__c` and `Retry_Count__c`.

```apex
public class FlakyMock implements HttpCalloutMock {
    public static Integer calls = 0;
    public HttpResponse respond(HttpRequest req) {
        calls++;
        HttpResponse r = new HttpResponse();
        r.setStatusCode(calls == 1 ? 503 : 200);
        r.setBody(calls == 1 ? '{"message":"busy"}' : '{"code":0}');
        return r;
    }
}
```

---

## B. Testing Inbound APIs

### Q15. How do you test an Apex REST service? [Basic]

Construct `RestRequest`/`RestResponse`, assign to `RestContext`, call the static method directly.

```apex
@IsTest
private class ZohoInvoiceUpsertResourceTest {
    @TestSetup
    static void setup() {
        insert new Account(Name = 'Acme', Zoho_Customer_Id__c = 'CUST1');
    }

    @IsTest
    static void upsert_createsInvoice() {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/zoho/v1/invoices';
        req.httpMethod = 'POST';
        req.addHeader('Content-Type', 'application/json');
        req.requestBody = Blob.valueOf('[{"invoice_id":"I1","customer_id":"CUST1","invoice_number":"INV-001","status":"sent","total":100,"balance":100}]');
        RestContext.request = req;
        RestContext.response = new RestResponse();

        Test.startTest();
        ZohoInvoiceUpsertResource.upsertInvoices();
        Test.stopTest();

        Assert.areEqual(200, RestContext.response.statusCode);
        Invoice__c inv = [SELECT Account__r.Name, Total__c FROM Invoice__c WHERE Zoho_Invoice_Id__c = 'I1'];
        Assert.areEqual('Acme', inv.Account__r.Name);
    }
}
```

---

### Q16. Test with path & query parameters, headers. [Basic]

```apex
req.requestURI = '/services/apexrest/zoho/v1/invoices/INV-001';
req.addParameter('includeLines', 'true');
req.addHeader('X-Correlation-Id', 'abc-123');
req.httpMethod = 'GET';
```

---

### Q17. Test negative cases (bad JSON, 400/404/207). [Intermediate]

- Malformed body → assert 400 and error message.
- Unknown ID on GET → 404.
- Mixed valid/invalid records (e.g., missing required field or non-existent parent External ID) → 207 with per-record errors; assert valid ones were committed.
- Idempotency: call twice with the same payload → still one record.
- Stale update: older `last_modified_time` → record unchanged.

---

### Q18. Testing as the integration user (`System.runAs`). [Intermediate]

Create a user with the integration permission set in the test and wrap calls in `System.runAs(intUser)` to verify permissions and loop-prevention logic based on user ID. Note `runAs` doesn't enforce user license limits and only affects sharing/record ownership checks + `UserInfo`; CRUD/FLS are enforced only where code uses USER_MODE/`stripInaccessible`.

---

## C. Testing Events

### Q19. How do you test Platform Event publishing and triggers? [Intermediate]

```apex
@IsTest
static void invoicePaid_updatesOpportunity() {
    Opportunity opp = TestDataFactory.createOpportunity();
    Invoice__c inv = new Invoice__c(Opportunity__c = opp.Id, Zoho_Invoice_Id__c = 'I1');
    insert inv;

    Test.startTest();
    Database.SaveResult sr = EventBus.publish(new Invoice_Paid__e(Invoice_Id__c = inv.Id));
    Test.stopTest(); // events delivered to triggers here

    Assert.isTrue(sr.isSuccess());
    Assert.areEqual('Paid', [SELECT Payment_Status__c FROM Opportunity WHERE Id = :opp.Id].Payment_Status__c);
}
```

---

### Q20. `Test.getEventBus().deliver()` vs `Test.stopTest()`. [Intermediate]

- `Test.stopTest()` delivers all published test events (once).
- `Test.getEventBus().deliver()` delivers events **on demand**, can be called multiple times — useful to deliver events, assert, publish more, deliver again, or to deliver events published by a subscriber (cascading).

---

### Q21. How do you test `EventBus.RetryableException` behavior? [Advanced]

Arrange for the handler to throw `RetryableException` (e.g., a test-visible flag), then call `Test.getEventBus().deliver()` repeatedly; each call redelivers the batch and `EventBus.TriggerContext.currentContext().retries` increments. Assert that after your cap the failure was logged.

---

### Q22. How do you simulate publish failures? [Advanced]

`Test.getEventBus().fail()` causes the publishing of queued test events to fail — used to test `EventPublishFailureCallback` implementations. (Publish After Commit events in tests are queued until delivery.)

---

### Q23. How do you test Change Data Capture triggers? [Intermediate]

```apex
@IsTest
static void accountChange_enqueuesSync() {
    Test.enableChangeDataCapture();          // generate change events in test
    Test.setMock(HttpCalloutMock.class, new ZohoInvoiceMock(200, '{"code":0}'));
    Account a = new Account(Name = 'Acme');
    insert a;
    Test.getEventBus().deliver();            // fire AccountChangeEvent trigger

    a.Name = 'Acme Pvt Ltd';
    update a;
    Test.startTest();
    Test.getEventBus().deliver();
    Test.stopTest();                         // queued sync job runs
    // assert log / status
}
```
`Test.enableChangeDataCapture()` enables change events for all CDC-supported entities in the test regardless of org CDC selection.

---

## D. Test Design Best Practices

### Q24. Structure of a good integration test class. [Intermediate]

- `@TestSetup` + `TestDataFactory` for data.
- One test per behavior: success, 4xx, 5xx/timeout, partial success, idempotency, loop prevention, bulk (200 records), permission (runAs).
- Mocks set before `startTest`; assertions after `stopTest`.
- Assert database state, logs, and the outgoing request — not just coverage.
- No `SeeAllData=true`.

---

### Q25. Dependency injection / interfaces for callouts – why? [Advanced]

Wrap the HTTP layer behind an interface (`IHttpClient`) or use `Test.isRunningTest()`-free design with a `@TestVisible` static instance. Lets you unit-test business logic without HTTP at all, test error paths easily, and swap implementations (e.g., stub API client). Salesforce's `System.StubProvider` (Stub API) can mock non-HTTP Apex dependencies.

```apex
public interface IZohoClient { HttpResponse send(HttpRequest req); }
public class ZohoClient implements IZohoClient { public HttpResponse send(HttpRequest r) { return new Http().send(r); } }
public class ZohoInvoiceService {
    @TestVisible static IZohoClient client = new ZohoClient();
}
```

---

### Q26. Using `@TestSetup`, `Test.startTest/stopTest`, `Assert` class. [Basic]

- `@TestSetup` runs once; each test gets a rolled-back copy of data.
- `startTest/stopTest` gives a fresh set of governor limits and forces async jobs/events to complete at `stopTest`.
- `Assert` class (Winter '23+): `Assert.areEqual`, `areNotEqual`, `isTrue`, `isFalse`, `isNull`, `isNotNull`, `isInstanceOfType`, `fail` — clearer than `System.assertEquals`.

---

### Q27. What should you assert in integration tests? [Intermediate]

1. Outgoing request: endpoint, method, headers, body mapping.
2. Records updated from response (external IDs, sync status).
3. Logs created with correct status.
4. Error paths flag records and don't throw unhandled exceptions.
5. No duplicate creation on retries (idempotency).
6. Loop prevention: inbound update does **not** enqueue an outbound job.

---

## E. Securing Integrations

### Q28. Principles of a secure Salesforce integration. [Intermediate]

1. **Authenticate** strongly (OAuth 2.0 JWT/Client Credentials, mTLS when needed); no passwords in code.
2. **Authorize** minimally (least-privilege user, minimal OAuth scopes).
3. **Protect secrets** (Named/External Credentials).
4. **Encrypt** in transit (TLS 1.2+) and at rest where required (Shield).
5. **Validate input** (inbound payloads, size, types; HMAC on webhooks).
6. **Restrict network** (IP ranges, private connectivity where available).
7. **Monitor & audit** (logs, Event Monitoring, alerts).
8. **Rotate** credentials/certs regularly.

---

### Q29. Least-privilege integration user – how to configure. [Intermediate]

- License: **Salesforce Integration** user license + profile **Minimum Access – API Only Integrations**.
- Permission set(s) per integration: object CRUD only where needed, FLS only for mapped fields, Apex class access for REST resources, External Credential principal access for outbound.
- No Modify/View All Data; no "Author Apex"; no admin perms.
- Login IP ranges limited to middleware IPs; connected app "admin pre-authorized".
- Separate users per external system (Zoho vs ERP) → clear audit trail & independent revocation.

---

### Q30. Why Named Credentials are the main secret-management tool. [Basic]

- Secrets (client secrets, passwords, tokens, API keys as auth parameters) are stored **encrypted** and never exposed to Apex or in metadata exports.
- Automatic header generation & OAuth refresh.
- Access controlled via permission sets.
- Environment-specific without code changes.

---

### Q31. Where should you NOT store secrets? [Basic]

- Hardcoded in Apex, LWC/JS, Static Resources.
- Plain Custom Settings/Custom Metadata (readable by admins and often by code/users; CMDT is deployable → secrets end up in source control).
- Regular custom fields, Documents, Files.
- Debug logs / Integration logs.
- Git repositories (watch `.env`, scratch org configs).

---

### Q32. Protected Custom Metadata / Protected Custom Settings – what do they actually protect? [Advanced]

"Protected" visibility only has meaning inside a **managed package**: records/settings are hidden from the subscriber org's code and API and only the package's own namespace code can read them. **In an unmanaged org (normal implementation), "protected" provides no real protection** — admins and org code can still see/read them. Also, CMDT records are metadata, so secrets would be visible in deployments/repos. Therefore for client projects: use **Named/External Credentials**; protected CMDT/settings are an ISV technique.

**Interview gem:** Saying this clearly signals real understanding.

---

### Q33. If you must store a token yourself, how? [Advanced]

(E.g., an API that Named Credentials can't handle.)
- Prefer a **Custom auth External Credential** with parameters and a custom header formula — still keeps secrets in credential storage.
- Otherwise: a **Protected Custom Setting** in a managed package, or an encrypted field (Shield / Classic encrypted text) with restrictive FLS, accessed only by an integration class running in system context; encrypt with `Crypto.encryptWithManagedIV` using a key stored separately (still weaker – key management is the hard part).
- Never log the token; mask in UIs; rotate.

---

### Q34. How do you prevent secrets from leaking in debug logs? [Intermediate]

- Use Named Credentials (merge fields are resolved after Apex, so logs don't contain secrets).
- Don't `System.debug(req)` with Authorization headers or full bodies containing PII.
- Mask sensitive fields in your logger (`maskFields = {'password','card_number','token'}`).
- Limit who has "View All Data"/debug log access; delete old logs.

---

### Q35. What is TLS and what does Salesforce require? [Basic]

Transport Layer Security encrypts data in transit. Salesforce requires **TLS 1.2 or higher** for inbound and outbound connections. Callouts must be HTTPS (HTTP allowed only for some legacy cases; avoid). Target servers must present a valid certificate chain.

---

### Q36. Encryption at rest options: Shield Platform Encryption vs Classic Encrypted fields. [Intermediate]

| | Classic Encryption (Encrypted Text field) | Shield Platform Encryption |
|---|---|---|
| License | Included | Paid add-on (Shield or standalone) |
| Field types | Custom Text (Encrypted) field only, 175 chars | Many standard & custom fields, files, attachments, search index, CDC/events (with options) |
| Masking | Yes (mask characters, "View Encrypted Data" permission) | No masking; transparent to authorized users |
| Key management | Salesforce managed | Tenant secrets, BYOK, Cache-Only Key Service |
| Functional impact | Limited (can't filter/sort) | Some limits (deterministic needed for filtering) |

---

### Q37. Deterministic vs probabilistic encryption. [Advanced]

- **Probabilistic** (default in Shield): same plaintext → different ciphertext each time; strongest; can't filter/match on the field in SOQL WHERE.
- **Deterministic**: same plaintext → same ciphertext; allows filtering, uniqueness, and matching (e.g., External ID matching for upsert) with case-sensitive or case-insensitive variants; slightly weaker.
For integrations using encrypted External IDs, deterministic encryption is needed.

---

### Q38. The `Crypto` class – what can it do? [Intermediate]

- `encrypt/decrypt`, `encryptWithManagedIV/decryptWithManagedIV` (AES128/192/256)
- `generateAesKey(size)`
- `generateDigest('SHA-256', data)` – hashes (payload hash for change detection)
- `generateMac('HmacSHA256', data, key)` – webhook signatures
- `sign` / `signWithCertificate` / `verify` – RSA signatures (e.g., JWT signing, partner request signing)
- `getRandomInteger/Long` – random numbers (nonces)

```apex
String payloadHash = EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(JSON.serialize(dto))));
```

---

### Q39. How do you secure an inbound Apex REST endpoint in code? [Advanced]

- Class `with sharing` (or explicit), and enforce CRUD/FLS where appropriate (`WITH USER_MODE`, `AccessLevel.USER_MODE`).
- Validate payload size, required fields, formats; reject unknown operations.
- Verify caller identity: allowed integration users / custom permission (`FeatureManagement.checkPermission('Zoho_Integration_API')`).
- For public sites: HMAC signature + timestamp + nonce, minimal guest user perms.
- Return generic error messages (no stack traces) to callers; log details internally.
- Rate-limit by caller where feasible (Platform Cache counters).

---

### Q40. SOQL injection in integration endpoints. [Intermediate]

Never concatenate inbound parameters into dynamic SOQL. Use bind variables (`:var`, or `Database.queryWithBinds`), `String.escapeSingleQuotes()` for unavoidable dynamic parts, and whitelist field/object names via Schema describe.

```apex
Map<String, Object> binds = new Map<String, Object>{ 'num' => RestContext.request.params.get('invoiceNumber') };
List<Invoice__c> r = Database.queryWithBinds('SELECT Id FROM Invoice__c WHERE Name = :num', binds, AccessLevel.USER_MODE);
```

---

### Q41. CRUD/FLS enforcement in integration code (USER_MODE, stripInaccessible). [Intermediate]

- `SELECT ... WITH USER_MODE` / `Database.query(q, AccessLevel.USER_MODE)` – enforces sharing + CRUD + FLS, throws on violation.
- `Database.insert(recs, AccessLevel.USER_MODE)` for DML.
- `Security.stripInaccessible(AccessType.READABLE, records)` – silently removes inaccessible fields (useful for building responses).
- `WITH SECURITY_ENFORCED` – older; prefer USER_MODE.
For system-to-system syncs running as a least-privilege integration user, user-mode enforcement makes the permission set the real security boundary.

---

### Q42. Monitoring & auditing integrations (Event Monitoring, Login History, Setup Audit Trail). [Intermediate]

- **Login History**: integration user logins, source IPs, auth method (OAuth flow), connected app.
- **Connected Apps OAuth Usage**: active tokens per app/user.
- **Setup Audit Trail**: changes to Named Credentials, connected apps, permissions.
- **Event Monitoring** (Shield/add-on; some log types free with 1-day retention): API, REST API, Bulk API, Apex callout (`ApexCallout` event type), Login events.
- **Transaction Security Policies**: block/alert on anomalies (e.g., huge report exports via API).
- Custom `Integration_Log__c` dashboards.

---

### Q43. How do you rotate secrets/certs without downtime? [Advanced]

- **Certs (JWT/mTLS):** create a new cert, upload to the partner/connected app alongside the old one (connected apps hold one cert, so coordinate a short window or use a second connected app/ECA), switch the Named Credential/External Credential, then remove the old.
- **Client secrets:** Connected apps support staged rotation of consumer secrets via the Consumer Details page (generate new, update clients, then remove old) — verify in current UI.
- **External Credential principals:** add a second principal with a different sequence number, then switch.
- Schedule reminders before expiry.

---

### Q44. Sandbox security for integrations after refresh. [Intermediate]

After refresh: Named Credential secrets/tokens aren't copied (re-authenticate to **sandbox** endpoints of the external system), emails default to "System email only", scheduled jobs may need re-scheduling. Use a `SandboxPostCopy` class to disable integrations / point configs to test endpoints so a sandbox never writes to production Zoho Books. Mask PII with Data Mask if required.

---

### Q45. Security review checklist for an integration. [Intermediate]

- [ ] Dedicated integration user, Integration license, minimal permission set
- [ ] OAuth flow appropriate (no username-password), minimal scopes
- [ ] Connected App/ECA policies: pre-authorized, IP enforcement, refresh token policy
- [ ] Named/External Credentials for all outbound secrets
- [ ] No secrets in code, CMDT, logs, repos
- [ ] TLS 1.2+, valid certs, expiry tracking
- [ ] Input validation, payload limits, HMAC for webhooks
- [ ] CRUD/FLS enforced appropriately; SOQL injection safe
- [ ] PII minimized and masked in logs
- [ ] Monitoring/alerting & audit trail
- [ ] Sandbox post-refresh safeguards
- [ ] Documented rotation & incident response

---

*Next: [06-Scenario-Questions.md](06-Scenario-Questions.md)*
