# 03 - Building Agent Actions (Developer Deep Dive)

> **Accuracy note:** Apex invocable patterns are stable platform features. Agent API endpoints, Agentforce DX CLI command names, and `GenAi*` metadata shapes are **version-dependent** and have been renamed across releases. Code samples marked *illustrative* show the shape; confirm exact names against current docs/CLI `--help` **(verify in current release notes)**.

**Difficulty tags:** 🟢 Basic · 🟡 Intermediate · 🔴 Advanced

---

## Table of Contents

**Part A - Invocable Apex for Agents**
- [Q1. How does an agent call Apex?](#q1-how-does-an-agent-call-apex)
- [Q2. Write a complete invocable Apex action for "Get Order Status".](#q2-write-a-complete-invocable-apex-action-for-get-order-status)
- [Q3. Why do descriptions on @InvocableMethod and @InvocableVariable matter so much?](#q3-why-do-descriptions-on-invocablemethod-and-invocablevariable-matter-so-much)
- [Q4. What makes a good vs bad action description? Examples.](#q4-what-makes-a-good-vs-bad-action-description-examples)
- [Q5. What @InvocableMethod and @InvocableVariable attributes should you know?](#q5-what-invocablemethod-and-invocablevariable-attributes-should-you-know)
- [Q6. What data types can action inputs/outputs use?](#q6-what-data-types-can-action-inputsoutputs-use)
- [Q7. Why must invocable methods be bulk-safe if the agent calls them once?](#q7-why-must-invocable-methods-be-bulk-safe-if-the-agent-calls-them-once)
- [Q8. How should actions report errors back to the LLM?](#q8-how-should-actions-report-errors-back-to-the-llm)
- [Q9. Write an action that creates a Case with validation and confirmation.](#q9-write-an-action-that-creates-a-case-with-validation-and-confirmation)
- [Q10. How do you design action outputs for the LLM?](#q10-how-do-you-design-action-outputs-for-the-llm)
- [Q11. How do you write an action that makes an external callout?](#q11-how-do-you-write-an-action-that-makes-an-external-callout)
- [Q12. How do you keep actions fast?](#q12-how-do-you-keep-actions-fast)
- [Q13. How do you unit test agent Apex actions?](#q13-how-do-you-unit-test-agent-apex-actions)
- [Q14. One big action or many small actions?](#q14-one-big-action-or-many-small-actions)
- [Q15. How do you handle lists/multiple results in outputs?](#q15-how-do-you-handle-listsmultiple-results-in-outputs)

**Part B - Flow Actions**
- [Q16. What kind of Flow can be an agent action?](#q16-what-kind-of-flow-can-be-an-agent-action)
- [Q17. Build a Flow action for "Check Product Availability".](#q17-build-a-flow-action-for-check-product-availability)
- [Q18. How do you return errors from a Flow action?](#q18-how-do-you-return-errors-from-a-flow-action)
- [Q19. Flow action pitfalls?](#q19-flow-action-pitfalls)

**Part C - Security and User Context**
- [Q20. Which user does an agent action run as?](#q20-which-user-does-an-agent-action-run-as)
- [Q21. How do you set up the Agent User for a Service Agent?](#q21-how-do-you-set-up-the-agent-user-for-a-service-agent)
- [Q22. Why did my action fail only in the deployed channel but work in Agent Builder preview?](#q22-why-did-my-action-fail-only-in-the-deployed-channel-but-work-in-agent-builder-preview)
- [Q23. with sharing, without sharing, USER_MODE - what should agent Apex use?](#q23-with-sharing-without-sharing-user_mode---what-should-agent-apex-use)
- [Q24. How do you identify and verify a customer in a Service Agent?](#q24-how-do-you-identify-and-verify-a-customer-in-a-service-agent)
- [Q25. Show code to resolve a WhatsApp user to a dealer Account.](#q25-show-code-to-resolve-a-whatsapp-user-to-a-dealer-account)
- [Q26. How do you prevent the LLM from passing someone else's record ID?](#q26-how-do-you-prevent-the-llm-from-passing-someone-elses-record-id)
- [Q27. How do you prevent SOQL injection in agent actions?](#q27-how-do-you-prevent-soql-injection-in-agent-actions)

**Part D - Agent API and Models API**
- [Q28. What is the Agent API?](#q28-what-is-the-agent-api)
- [Q29. How do you authenticate to the Agent API?](#q29-how-do-you-authenticate-to-the-agent-api)
- [Q30. Show the Agent API session lifecycle with example requests.](#q30-show-the-agent-api-session-lifecycle-with-example-requests)
- [Q31. Synchronous vs streaming responses in Agent API?](#q31-synchronous-vs-streaming-responses-in-agent-api)
- [Q32. How do you pass context/variables via the Agent API?](#q32-how-do-you-pass-contextvariables-via-the-agent-api)
- [Q33. Agent API use cases and pitfalls?](#q33-agent-api-use-cases-and-pitfalls)
- [Q34. What is the Models API and how do you call it?](#q34-what-is-the-models-api-and-how-do-you-call-it)
- [Q35. How do you invoke an agent from Flow or Apex?](#q35-how-do-you-invoke-an-agent-from-flow-or-apex)

**Part E - Agentforce DX and Metadata**
- [Q36. What is Agentforce DX?](#q36-what-is-agentforce-dx)
- [Q37. Which metadata types make up an agent?](#q37-which-metadata-types-make-up-an-agent)
- [Q38. GenAiPlanner vs GenAiPlannerBundle?](#q38-genaiplanner-vs-genaiplannerbundle)
- [Q39. What does a GenAiPlugin (topic) look like in XML?](#q39-what-does-a-genaiplugin-topic-look-like-in-xml)
- [Q40. What does a GenAiFunction (action) look like?](#q40-what-does-a-genaifunction-action-look-like)
- [Q41. How do you retrieve and deploy an agent with the CLI?](#q41-how-do-you-retrieve-and-deploy-an-agent-with-the-cli)
- [Q42. How do you generate an agent from a spec with the CLI?](#q42-how-do-you-generate-an-agent-from-a-spec-with-the-cli)
- [Q43. How do you run agent tests from the CLI / CI?](#q43-how-do-you-run-agent-tests-from-the-cli--ci)
- [Q44. What are the deployment gotchas for agents?](#q44-what-are-the-deployment-gotchas-for-agents)
- [Q45. How do you package an agent for AppExchange / ISV?](#q45-how-do-you-package-an-agent-for-appexchange--isv)

**Part F - Advanced Patterns**
- [Q46. How do you build custom UI for agent responses (rich output)?](#q46-how-do-you-build-custom-ui-for-agent-responses-rich-output)
- [Q47. How do you log/observe what your actions are doing?](#q47-how-do-you-logobserve-what-your-actions-are-doing)
- [Q48. How would you make an action idempotent?](#q48-how-would-you-make-an-action-idempotent)
- [Q49. How do you handle long-running work started by an agent?](#q49-how-do-you-handle-long-running-work-started-by-an-agent)
- [Q50. Code review: what's wrong with this agent action?](#q50-code-review-whats-wrong-with-this-agent-action)

---

## Part A - Invocable Apex for Agents

### Q1. How does an agent call Apex?
**Difficulty:** 🟢

**Answer:**
Any `public static` method annotated with **`@InvocableMethod`** in a top-level class can be registered as an agent action (Agent Builder → New Agent Action → Reference Action Type: **Apex** → select it). The platform passes a `List<Request>` (usually size 1 for agents) and expects `List<Response>` of the same size/order. The LLM sees the action label, description, and input/output descriptions, decides to call it, fills inputs, and reads outputs.

```
LLM planner ──(choose action, fill inputs)──► Platform ──► YourClass.method(List<Request>)
                                                          │ runs as running user
LLM planner ◄──(outputs + descriptions)────── Platform ◄──┘ List<Response>
```

---

### Q2. Write a complete invocable Apex action for "Get Order Status".
**Difficulty:** 🟡

**Answer:**

```apex
/**
 * Agent action: returns status details for an order belonging to the verified dealer.
 * Security: runs with sharing + USER_MODE; account comes from a verified context variable,
 * never from free text typed by the user.
 */
public with sharing class GetOrderStatusAction {

    public class Request {
        @InvocableVariable(
            label='Order Number'
            description='The order number the dealer is asking about, e.g. 00012345 or SO-12345. Ask the dealer for it if not provided. Do not guess.'
            required=true
        )
        public String orderNumber;

        @InvocableVariable(
            label='Verified Dealer Account Id'
            description='Salesforce Account Id of the verified dealer. Use the value from the Verify Dealer action output. Never take this from the dealer message.'
            required=true
        )
        public Id dealerAccountId;
    }

    public class Response {
        @InvocableVariable(label='Found' description='True if an order with this number exists for this dealer.')
        public Boolean found;

        @InvocableVariable(label='Status' description='Current order status, e.g. Draft, Activated, Dispatched, Delivered.')
        public String status;

        @InvocableVariable(label='Dispatch Date' description='Date the order was dispatched, if dispatched.')
        public Date dispatchDate;

        @InvocableVariable(label='Expected Delivery Date' description='Expected delivery date. Share it with the dealer if present.')
        public Date expectedDeliveryDate;

        @InvocableVariable(label='Message For Agent' description='Guidance for the agent on what to tell the dealer, especially when the order is not found.')
        public String messageForAgent;
    }

    @InvocableMethod(
        label='Get Order Status'
        description='Looks up the status, dispatch date, and expected delivery date of an existing order for the verified dealer. Use when the dealer asks where their order is, when it will arrive, or whether it has shipped.'
        category='Dealer Orders'
    )
    public static List<Response> getStatus(List<Request> requests) {
        // 1. Collect inputs (bulk-safe)
        Set<String> orderNumbers = new Set<String>();
        Set<Id> accountIds = new Set<Id>();
        for (Request r : requests) {
            if (String.isNotBlank(r.orderNumber)) {
                orderNumbers.add(normalize(r.orderNumber));
            }
            accountIds.add(r.dealerAccountId);
        }

        // 2. One query for all requests
        Map<String, Order> orderByKey = new Map<String, Order>();
        if (!orderNumbers.isEmpty()) {
            for (Order o : [
                SELECT Id, OrderNumber, Status, AccountId,
                       Dispatch_Date__c, Expected_Delivery_Date__c
                FROM Order
                WHERE OrderNumber IN :orderNumbers
                  AND AccountId IN :accountIds
                WITH USER_MODE
            ]) {
                orderByKey.put(o.AccountId + '|' + o.OrderNumber, o);
            }
        }

        // 3. Build responses in the same order as requests
        List<Response> responses = new List<Response>();
        for (Request r : requests) {
            Response res = new Response();
            Order o = orderByKey.get(r.dealerAccountId + '|' + normalize(r.orderNumber));
            if (o == null) {
                res.found = false;
                res.messageForAgent = 'No order with this number was found for this dealer. '
                    + 'Ask the dealer to double-check the number, or offer to create a support case.';
            } else {
                res.found = true;
                res.status = o.Status;
                res.dispatchDate = o.Dispatch_Date__c;
                res.expectedDeliveryDate = o.Expected_Delivery_Date__c;
                res.messageForAgent = 'Share the status and expected delivery date. Do not share internal IDs.';
            }
            responses.add(res);
        }
        return responses;
    }

    private static String normalize(String input) {
        if (input == null) return null;
        // Accept "SO-12345" or "12345": strip non-digits and left-pad to 8 (OrderNumber auto-number format example)
        String digits = input.replaceAll('[^0-9]', '');
        return digits.leftPad(8, '0');
    }
}
```

Key design points: **descriptions written for an LLM**, **bulk-safe**, **USER_MODE**, **no exceptions to the LLM - structured "not found" output with guidance**, **input normalization** (users type formats inconsistently), and the account ID bound from verified context.

---

### Q3. Why do descriptions on @InvocableMethod and @InvocableVariable matter so much?
**Difficulty:** 🟢

**Answer:**
The LLM **has no access to your code**. It sees only:
- action **label + description** (→ *should I call this action?*),
- input **labels + descriptions + types + required** (→ *what values do I pass, where do I get them?*),
- output **labels + descriptions** (→ *what does this result mean, what do I say?*).

So descriptions are effectively the **API contract and the prompt**. Poor descriptions cause: wrong action chosen, action not chosen, hallucinated inputs (e.g., inventing an ID), misinterpreted outputs. When the action is added to an agent, descriptions are copied into the action's **instructions**, which you can refine in Agent Builder (the Agent Builder copy is what the agent uses; changing the Apex annotation later doesn't necessarily update the existing agent action **(verify in current release notes)**).

---

### Q4. What makes a good vs bad action description? Examples.
**Difficulty:** 🟡

**Answer:**

| | Bad | Good |
|---|---|---|
| Method | "Gets order" | "Looks up status, dispatch date and expected delivery date of an EXISTING order for the verified dealer. Use when the dealer asks where their order is or when it will arrive. Not for creating orders." |
| Input | "id" | "The order number the dealer mentions, e.g. SO-12345. Ask the dealer if missing. Do not guess." |
| Output | "result" | "Expected delivery date. Share with the dealer if present; if blank, say the date is not yet confirmed." |

Principles: **when to use**, **when NOT to use**, **format/examples**, **source of value**, **what to do if missing**, and distinct wording versus sibling actions.

---

### Q5. What @InvocableMethod and @InvocableVariable attributes should you know?
**Difficulty:** 🟡

**Answer:**
`@InvocableMethod`:
- `label` - display name.
- `description` - what it does (LLM-facing for agents).
- `category` - grouping in Flow Builder.
- `callout=true` - declares the method makes callouts (lets Flow know about transaction boundaries).
- `capabilityType` - used for prompt template grounding (file 02).
- `iconName`, `configurationEditor` - Flow UI customization.

`@InvocableVariable`:
- `label`, `description`, `required`.
- `placeholderText` (newer API versions) **(verify)**.
- `defaultValue` (newer API versions) **(verify)**.

Rules: one `@InvocableMethod` per class; method must be `static` and `public`/`global`; input is a `List` of a primitive, sObject, or a class with `@InvocableVariable` fields; output is a `List` of the same shapes.

---

### Q6. What data types can action inputs/outputs use?
**Difficulty:** 🟡

**Answer:**
- Primitives: `String`, `Integer`, `Decimal`, `Double`, `Long`, `Boolean`, `Date`, `DateTime`, `Time`, `Id`.
- `sObject` types (specific like `Account` or generic).
- Lists of the above.
- **Apex-defined types** (classes with `@InvocableVariable`/`@AuraEnabled` fields) - supported for agent actions with structured outputs; complex types can be rendered with **Lightning Types** for custom UI in some channels **(verify in current release notes)**.

Practical advice: keep **inputs primitive** (LLMs fill strings/numbers well); return outputs as simple fields or small lists; avoid giant sObjects with dozens of fields (noise for the LLM, possible FLS leakage).

---

### Q7. Why must invocable methods be bulk-safe if the agent calls them once?
**Difficulty:** 🟡

**Answer:**
1. The **same invocable** is often reused from Flow (record-triggered flows can batch up to 200 interviews into one call), Apex, or REST.
2. The platform contract is `List<Request>` → `List<Response>` with **matching size and order**; returning the wrong size breaks Flow/agent mapping.
3. Governor limits: SOQL in a loop over 200 requests → 101 SOQL exception.
4. Code reviewers will flag it; it's an expected habit at 3+ years.

Pattern: collect inputs → single query/DML → map results back by key → build responses in request order.

---

### Q8. How should actions report errors back to the LLM?
**Difficulty:** 🔴

**Answer:**
If your action **throws an unhandled exception**, the agent usually gets a generic failure and replies with something vague ("Something went wrong") - poor UX and no recovery path. Better:

1. **Catch expected failures** (not found, validation failure, callout timeout) and return a structured output: `success=false`, `errorCode`, `messageForAgent` with **recovery guidance** ("Ask for a valid 8-digit order number", "Offer escalation").
2. **Never** return stack traces, internal IDs, SOQL, or system details (leakage risk and confuses the LLM).
3. **Log** the technical detail server-side (custom log object / Platform Event / Nebula Logger) with a correlation ID.
4. For unexpected exceptions, catch at the top level, log, and return a safe generic message with escalation hint.

```apex
public class ActionResult {
    @InvocableVariable(description='True if the operation succeeded.')
    public Boolean success;
    @InvocableVariable(description='Machine-readable error code: NOT_FOUND, INVALID_INPUT, NOT_ALLOWED, SYSTEM_ERROR. Blank on success.')
    public String errorCode;
    @InvocableVariable(description='What the agent should tell the user or do next.')
    public String messageForAgent;
}
```

Deciding when to **throw**: if the transaction must roll back DML and you prefer the platform's failure, throwing is acceptable, but still convert to a friendly message where possible.

---

### Q9. Write an action that creates a Case with validation and confirmation.
**Difficulty:** 🟡

**Answer:**

```apex
public with sharing class CreateDealerCaseAction {

    public class Request {
        @InvocableVariable(label='Verified Dealer Account Id' required=true
            description='Account Id from the Verify Dealer action. Never from user text.')
        public Id dealerAccountId;

        @InvocableVariable(label='Verified Contact Id' required=false
            description='Contact Id of the verified dealer contact, from Verify Dealer output.')
        public Id contactId;

        @InvocableVariable(label='Issue Category' required=true
            description='One of: Damaged Goods, Short Supply, Delayed Delivery, Billing, Scheme Query, Other. Pick the best match from the dealer message.')
        public String category;

        @InvocableVariable(label='Issue Description' required=true
            description='A clear one-paragraph summary of the dealer problem in English, including product names, quantities and order number if mentioned.')
        public String description;

        @InvocableVariable(label='Related Order Number' required=false
            description='Order number if the dealer mentioned one.')
        public String orderNumber;
    }

    public class Response {
        @InvocableVariable(description='True if the case was created.')
        public Boolean success;
        @InvocableVariable(description='Case number to share with the dealer for reference.')
        public String caseNumber;
        @InvocableVariable(description='Guidance for the agent on what to tell the dealer.')
        public String messageForAgent;
    }

    private static final Set<String> ALLOWED = new Set<String>{
        'Damaged Goods', 'Short Supply', 'Delayed Delivery', 'Billing', 'Scheme Query', 'Other'
    };

    @InvocableMethod(
        label='Create Dealer Case'
        description='Creates a support case for the verified dealer when their issue cannot be resolved in the conversation (damaged goods, short supply, delays, billing). Requires a category and description. Returns the case number.'
    )
    public static List<Response> createCases(List<Request> requests) {
        List<Response> responses = new List<Response>();
        List<Case> toInsert = new List<Case>();
        List<Integer> insertIndexes = new List<Integer>();

        for (Integer i = 0; i < requests.size(); i++) {
            Request r = requests[i];
            Response res = new Response();
            responses.add(res);

            String category = ALLOWED.contains(r.category) ? r.category : 'Other';
            if (String.isBlank(r.description) || r.description.length() < 10) {
                res.success = false;
                res.messageForAgent = 'Ask the dealer to describe the issue in more detail before creating a case.';
                continue;
            }
            toInsert.add(new Case(
                AccountId = r.dealerAccountId,
                ContactId = r.contactId,
                Subject = category + (String.isNotBlank(r.orderNumber) ? ' - Order ' + r.orderNumber : ''),
                Description = r.description.left(32000),
                Type = category,
                Origin = 'WhatsApp',
                Created_By_Agent__c = true
            ));
            insertIndexes.add(i);
        }

        if (!toInsert.isEmpty()) {
            Database.SaveResult[] results = Database.insert(toInsert, false, AccessLevel.USER_MODE);
            Set<Id> createdIds = new Set<Id>();
            for (Database.SaveResult sr : results) {
                if (sr.isSuccess()) createdIds.add(sr.getId());
            }
            Map<Id, Case> created = new Map<Id, Case>(
                [SELECT Id, CaseNumber FROM Case WHERE Id IN :createdIds WITH USER_MODE]
            );
            for (Integer j = 0; j < results.size(); j++) {
                Response res = responses[insertIndexes[j]];
                if (results[j].isSuccess()) {
                    res.success = true;
                    res.caseNumber = created.get(results[j].getId()).CaseNumber;
                    res.messageForAgent = 'Tell the dealer their case number and that the support team will respond within 24 hours.';
                } else {
                    res.success = false;
                    // log results[j].getErrors() server-side
                    res.messageForAgent = 'The case could not be created. Apologize and offer to transfer to a human agent.';
                }
            }
        }
        return responses;
    }
}
```

In Agent Builder, enable **Require user confirmation** on this action so the agent confirms "Shall I raise a case for 20 damaged cartons on order 4512?" before creating.

The `Created_By_Agent__c` flag (and Origin) is exactly how you **measure** deflection vs. manual case creation (see file 06 on how the 50% reduction was measured).

---

### Q10. How do you design action outputs for the LLM?
**Difficulty:** 🟡

**Answer:**
- **Return only what's needed** for the reply; fewer fields = less confusion and less leakage.
- **Human-readable values** (status labels, formatted dates) rather than codes.
- Include **flags** (`found`, `success`) to make branching easy.
- Include a **`messageForAgent`** with guidance when outcomes vary.
- For lists, return **small, pre-sorted** collections (top 3-5).
- Use output descriptions to explain meaning and display rules.
- Mark outputs "show in conversation" only when the raw output is user-friendly.

---

### Q11. How do you write an action that makes an external callout?
**Difficulty:** 🔴

**Answer:**

```apex
public with sharing class CheckStockAction {

    public class Request {
        @InvocableVariable(required=true description='Product SKU code, e.g. BIS-100G. Use the Find Product action first if the dealer gives a product name.')
        public String sku;
        @InvocableVariable(required=true description='Verified dealer Account Id from Verify Dealer.')
        public Id dealerAccountId;
    }

    public class Response {
        @InvocableVariable(description='True if the stock service responded successfully.')
        public Boolean success;
        @InvocableVariable(description='Available quantity in cartons at the dealer\'s depot.')
        public Integer availableCartons;
        @InvocableVariable(description='Guidance for the agent.')
        public String messageForAgent;
    }

    @InvocableMethod(
        label='Check Stock Availability'
        description='Checks real-time carton stock for a product SKU at the depot that serves the verified dealer.'
        callout=true
    )
    public static List<Response> check(List<Request> requests) {
        // Look up depot per dealer in one query
        Set<Id> accIds = new Set<Id>();
        for (Request r : requests) accIds.add(r.dealerAccountId);
        Map<Id, Account> accounts = new Map<Id, Account>(
            [SELECT Id, Depot_Code__c FROM Account WHERE Id IN :accIds WITH USER_MODE]
        );

        List<Response> out = new List<Response>();
        for (Request r : requests) { // agents send 1 request; keep callouts bounded
            Response res = new Response();
            try {
                HttpRequest req = new HttpRequest();
                // Named Credential 'ERP_Inventory' handles auth; no secrets in code
                req.setEndpoint('callout:ERP_Inventory/v1/stock?sku='
                    + EncodingUtil.urlEncode(r.sku, 'UTF-8')
                    + '&depot=' + EncodingUtil.urlEncode(accounts.get(r.dealerAccountId).Depot_Code__c, 'UTF-8'));
                req.setMethod('GET');
                req.setTimeout(10000); // keep chat responsive

                HttpResponse httpRes = new Http().send(req);
                if (httpRes.getStatusCode() == 200) {
                    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(httpRes.getBody());
                    res.success = true;
                    res.availableCartons = Integer.valueOf(body.get('availableCartons'));
                    res.messageForAgent = res.availableCartons > 0
                        ? 'Share the available quantity.'
                        : 'Tell the dealer the item is currently out of stock at their depot.';
                } else if (httpRes.getStatusCode() == 404) {
                    res.success = false;
                    res.messageForAgent = 'SKU not recognized. Ask the dealer to confirm the product.';
                } else {
                    res.success = false;
                    res.messageForAgent = 'Stock system is unavailable. Apologize and suggest trying later or raising a case.';
                }
            } catch (CalloutException e) {
                res.success = false;
                res.messageForAgent = 'Stock system timed out. Apologize and offer to raise a case.';
            }
            out.add(res);
        }
        return out;
    }
}
```

Test with `HttpCalloutMock`. Security: Named Credential + External Credential with a principal granted via permission set to the **agent user**. URL-encode user input; never let the LLM supply the endpoint.

---

### Q12. How do you keep actions fast?
**Difficulty:** 🟡

**Answer:**
Chat users notice > 5-10s. Agents may call several actions per turn plus LLM steps.
- Selective SOQL with indexed filters, `LIMIT`.
- Callout timeouts of a few seconds; cache static data (Platform Cache) like product catalogs.
- Combine sequential lookups into one action when always done together.
- Avoid synchronous heavy work - hand off to Queueable and tell the user you'll update them.
- Avoid unnecessary prompt-template-in-action chains when a direct output suffices.

---

### Q13. How do you unit test agent Apex actions?
**Difficulty:** 🟡

**Answer:**

```apex
@IsTest
private class GetOrderStatusActionTest {

    @TestSetup
    static void setup() {
        Account dealer = new Account(Name = 'Dealer A');
        Account other  = new Account(Name = 'Dealer B');
        insert new List<Account>{ dealer, other };
        Contract c = new Contract(AccountId = dealer.Id, StartDate = Date.today(), ContractTerm = 12);
        insert c;
        // Order creation requires Pricebook etc. depending on org config; simplified:
        insert new Order(AccountId = dealer.Id, EffectiveDate = Date.today(), Status = 'Draft',
                         ContractId = c.Id, Expected_Delivery_Date__c = Date.today().addDays(3));
    }

    @IsTest
    static void returnsStatusForOwnOrder() {
        Order o = [SELECT OrderNumber, AccountId FROM Order LIMIT 1];
        GetOrderStatusAction.Request r = new GetOrderStatusAction.Request();
        r.orderNumber = 'SO-' + o.OrderNumber;   // test normalization
        r.dealerAccountId = o.AccountId;

        Test.startTest();
        List<GetOrderStatusAction.Response> res = GetOrderStatusAction.getStatus(new List<GetOrderStatusAction.Request>{ r });
        Test.stopTest();

        Assert.areEqual(1, res.size());
        Assert.isTrue(res[0].found);
        Assert.areEqual('Draft', res[0].status);
    }

    @IsTest
    static void doesNotReturnOtherDealersOrder() {
        Order o = [SELECT OrderNumber FROM Order LIMIT 1];
        Account other = [SELECT Id FROM Account WHERE Name = 'Dealer B'];
        GetOrderStatusAction.Request r = new GetOrderStatusAction.Request();
        r.orderNumber = o.OrderNumber;
        r.dealerAccountId = other.Id;

        List<GetOrderStatusAction.Response> res = GetOrderStatusAction.getStatus(new List<GetOrderStatusAction.Request>{ r });
        Assert.isFalse(res[0].found, 'Must not leak another dealer\'s order');
    }

    @IsTest
    static void bulkRequestsKeepOrder() {
        List<GetOrderStatusAction.Request> reqs = new List<GetOrderStatusAction.Request>();
        Id accId = [SELECT Id FROM Account WHERE Name = 'Dealer A'].Id;
        for (Integer i = 0; i < 200; i++) {
            GetOrderStatusAction.Request r = new GetOrderStatusAction.Request();
            r.orderNumber = String.valueOf(i);
            r.dealerAccountId = accId;
            reqs.add(r);
        }
        Test.startTest();
        List<GetOrderStatusAction.Response> res = GetOrderStatusAction.getStatus(reqs);
        Test.stopTest();
        Assert.areEqual(200, res.size());
        Assert.isTrue(Limits.getQueries() < 5);
    }

    @IsTest
    static void runsAsRestrictedAgentUser() {
        // Use System.runAs with a user that has only the agent permission set to prove access works
        // (create user with the same profile/permission sets as the agent user)
    }
}
```

Plus **agent-level tests** (Testing Center) to verify the agent *chooses* this action - Apex tests can't test LLM selection.

---

### Q14. One big action or many small actions?
**Difficulty:** 🔴

**Answer:**

| Many small actions | Fewer composite actions |
|---|---|
| Flexible; LLM composes | Deterministic sequence |
| More LLM planning steps → latency/cost | Faster, cheaper |
| More chances to pick wrong/misorder | Less flexibility |
| Reusable across topics | Specialized |

Guideline: if steps **always** happen together and order matters (verify → fetch), **compose them** (or enforce with variables/filters). If the user may need different combinations (check stock, then maybe place order), keep separate. Avoid "god actions" with mode parameters (`operation = 'get'|'update'|'delete'`) - LLMs misuse them, and permissions get muddy.

---

### Q15. How do you handle lists/multiple results in outputs?
**Difficulty:** 🟡

**Answer:**
Options:
1. Return a **formatted String** summary ("1) SO-123 Dispatched ETA 12 Oct; 2) …") - simplest for the LLM.
2. Return `List<String>` or a list of Apex-defined type objects.
3. Use Lightning Types for rich rendering in supported channels.

Limit to a small number (e.g., latest 3-5) and include total count ("showing 3 of 12; ask the dealer for an order number to narrow down").

---

## Part B - Flow Actions

### Q16. What kind of Flow can be an agent action?
**Difficulty:** 🟢

**Answer:**
**Autolaunched Flows (no trigger)** with input/output variables marked **Available for input/output**. Screen flows aren't used as agent actions (no screens in conversation). Variable **descriptions** in Flow act like `@InvocableVariable` descriptions for the LLM, so fill them in.

---

### Q17. Build a Flow action for "Check Product Availability".
**Difficulty:** 🟡

**Answer:**

```
Flow: Agent_Check_Product_Availability (Autolaunched)
Variables:
  in_productName (Text, input)  desc: "Product name or SKU the dealer asked about"
  in_dealerAccountId (Text, input) desc: "Verified dealer Account Id; from Verify Dealer"
  out_found (Boolean, output) desc: "True if the product was found"
  out_summary (Text, output) desc: "Availability summary to share with the dealer"

Elements:
 1. Get Records: Product2 WHERE (Name CONTAINS in_productName OR ProductCode = in_productName)
    AND IsActive = true  -> first record
 2. Decision: Product found?
    ├─ No  -> Assignment: out_found=false, out_summary="Product not found; ask for exact name or SKU"
    └─ Yes -> Get Records: Depot_Stock__c WHERE Product__c = {!product.Id}
               AND Depot__c = {!dealer.Depot__c}
             Assignment: out_found=true,
               out_summary = product.Name & " - " & TEXT(stock.Available_Cartons__c) & " cartons available"
```

Then add as agent action; refine instructions in Agent Builder.

---

### Q18. How do you return errors from a Flow action?
**Difficulty:** 🟡

**Answer:**
- Add **Fault paths** on Get/Update/Create/Callout elements → Assignment sets `out_success=false`, `out_message` with guidance; optionally create a log record.
- Don't let unhandled faults propagate (the agent sees a generic failure and the admin gets a fault email).
- Use `{!$Flow.FaultMessage}` only in logs, not in agent outputs.

---

### Q19. Flow action pitfalls?
**Difficulty:** 🟡

**Answer:**
- Missing variable descriptions → poor input filling.
- `CONTAINS` searches returning wrong record when multiple match - handle multiple results (ask user to choose).
- Running context: autolaunched flows invoked by agents run in the running user's context but **flow-level "run in system context"** settings can elevate access - review!
- Loops with Get Records inside (limits).
- Agent user lacks permission to **run flows** or access objects.
- Flow version activation: agent references the flow API name; activating a new version changes agent behavior immediately - test first.

---

## Part C - Security and User Context

### Q20. Which user does an agent action run as?
**Difficulty:** 🟡

**Answer:**
- **Employee agents**: as the **logged-in user**. Their profile, permission sets, sharing, FLS apply.
- **Service Agents**: as the configured **agent user** (a dedicated user with a special license, often "Einstein Agent User"/agent user license, created during setup or selected). All customer conversations run with that user's permissions.
- **Agent API**: depends on agent type and connected app run-as/session configuration **(verify)**.
- **Flow/Apex `without sharing`** or flow system context can **elevate** beyond the running user.

Implication: for Service Agents, **row-level security per customer is NOT automatic** - the agent user can typically see all records it's granted; your actions must filter by the verified customer.

---

### Q21. How do you set up the Agent User for a Service Agent?
**Difficulty:** 🟡

**Answer:**
Typical setup **(names vary by release - verify)**:
1. During agent creation, choose "create a new agent user" or select an existing one; it uses a dedicated user license for agents.
2. Assign required permission sets (Salesforce provides base ones for service agents, e.g., an "Agentforce Service Agent" related permission set), plus **your own permission set** granting:
   - Object/field access needed by actions (Order read, Case create, etc.)
   - **Apex class access** for each invocable class used
   - Access to flows (Run Flows or flow-specific access)
   - Access to Knowledge (data categories, article types/record types) if using Knowledge
   - External Credential principal access for callouts
   - MessagingSession / MessagingEndUser read for identity resolution
3. Least privilege: no "View All Data", no "Modify All".
4. Document the permission set as part of the deployment package.

---

### Q22. Why did my action fail only in the deployed channel but work in Agent Builder preview?
**Difficulty:** 🔴

**Answer:**
Classic! Causes:
1. **Running user differs**: preview may run as **you** (admin) vs the channel runs as the **agent user** with fewer permissions → missing Apex class access, FLS, object access, Knowledge access, or Named Credential principal access.
2. **Context variables** missing in preview (no real MessagingSession) vs present in channel, or vice versa.
3. **Agent version** - the channel uses the active version; you edited a different one.
4. **Channel routing** - Omni flow routes to a different agent or fallback queue.
5. Messaging-specific formatting issues.

Debug: Plan Tracer/event logs for the real session, debug logs for the agent user (set trace flag on the agent user), check permission sets, use `System.runAs` tests.

---

### Q23. with sharing, without sharing, USER_MODE - what should agent Apex use?
**Difficulty:** 🟡

**Answer:**
- Default: **`with sharing`** class + **`WITH USER_MODE`** SOQL + `Database.insert(records, AccessLevel.USER_MODE)` → enforces sharing, CRUD and FLS of the running user.
- Use `without sharing` only for narrowly-scoped, reviewed helper methods (e.g., a lookup the agent user mustn't have direct access to), and **still filter by verified identity**.
- `inherited sharing` for utility classes.
- `Security.stripInaccessible` when you need to remove fields the user can't see from results.

---

### Q24. How do you identify and verify a customer in a Service Agent?
**Difficulty:** 🔴

**Answer:**
Options by channel:
- **Authenticated Messaging for Web/In-App** (user verification with JWT): the session is tied to a verified identity → map to Contact/Account.
- **Experience Cloud** logged-in user.
- **WhatsApp/SMS**: phone number is known (`MessagingEndUser.MessagingPlatformKey`); map to Contact by phone. Phone number is a reasonable identifier but consider SIM changes/shared phones; for sensitive operations add **OTP verification** (send code via email/SMS, verify via action) - Salesforce templates include customer verification topics/actions **(verify in current release notes)**.
- **Anonymous**: only public information (FAQ, product info) - no personal data.

After verification, store `verifiedContactId/AccountId` in **agent variables** and gate data actions with **filters**.

---

### Q25. Show code to resolve a WhatsApp user to a dealer Account.
**Difficulty:** 🔴

**Answer:**

```apex
public with sharing class VerifyDealerAction {

    public class Request {
        @InvocableVariable(required=true label='Messaging Session Id'
            description='The current MessagingSession Id. Map this from the session context variable; never ask the user for it.')
        public Id messagingSessionId;
    }

    public class Response {
        @InvocableVariable(description='True if the sender is a registered, active dealer.')
        public Boolean isVerified;
        @InvocableVariable(description='Verified dealer Account Id. Use as input for dealer-specific actions.')
        public Id dealerAccountId;
        @InvocableVariable(description='Verified dealer Contact Id.')
        public Id contactId;
        @InvocableVariable(description='Dealer first name to personalize greetings.')
        public String firstName;
        @InvocableVariable(description='Guidance for the agent.')
        public String messageForAgent;
    }

    @InvocableMethod(
        label='Verify Dealer'
        description='Identifies the dealer from the WhatsApp number of the current conversation. Run this before any action that needs dealer-specific data.'
    )
    public static List<Response> verify(List<Request> requests) {
        Set<Id> sessionIds = new Set<Id>();
        for (Request r : requests) sessionIds.add(r.messagingSessionId);

        // Session -> MessagingEndUser (contains the platform key, i.e., the WhatsApp number, and optional ContactId)
        Map<Id, MessagingSession> sessions = new Map<Id, MessagingSession>([
            SELECT Id, MessagingEndUserId, MessagingEndUser.MessagingPlatformKey, MessagingEndUser.ContactId
            FROM MessagingSession
            WHERE Id IN :sessionIds
            WITH USER_MODE
        ]);

        // Prefer an explicit ContactId link; fall back to phone match (normalized)
        Set<Id> contactIds = new Set<Id>();
        Set<String> phones = new Set<String>();
        for (MessagingSession s : sessions.values()) {
            if (s.MessagingEndUser.ContactId != null) {
                contactIds.add(s.MessagingEndUser.ContactId);
            } else {
                phones.add(normalizePhone(s.MessagingEndUser.MessagingPlatformKey));
            }
        }

        Map<Id, Contact> byId = new Map<Id, Contact>();
        Map<String, List<Contact>> byPhone = new Map<String, List<Contact>>();
        for (Contact c : [
            SELECT Id, FirstName, AccountId, Normalized_Mobile__c, Account.Dealer_Status__c
            FROM Contact
            WHERE (Id IN :contactIds OR Normalized_Mobile__c IN :phones)
              AND Account.RecordType.DeveloperName = 'Dealer'
            WITH USER_MODE
        ]) {
            byId.put(c.Id, c);
            if (c.Normalized_Mobile__c != null) {
                if (!byPhone.containsKey(c.Normalized_Mobile__c)) byPhone.put(c.Normalized_Mobile__c, new List<Contact>());
                byPhone.get(c.Normalized_Mobile__c).add(c);
            }
        }

        List<Response> out = new List<Response>();
        for (Request r : requests) {
            Response res = new Response();
            res.isVerified = false;
            MessagingSession s = sessions.get(r.messagingSessionId);
            Contact match;
            if (s != null && s.MessagingEndUser.ContactId != null) {
                match = byId.get(s.MessagingEndUser.ContactId);
            } else if (s != null) {
                List<Contact> candidates = byPhone.get(normalizePhone(s.MessagingEndUser.MessagingPlatformKey));
                if (candidates != null && candidates.size() == 1) match = candidates[0];
                // >1 match: ambiguous -> treat as unverified, route to human
            }
            if (match != null && match.Account.Dealer_Status__c == 'Active') {
                res.isVerified = true;
                res.dealerAccountId = match.AccountId;
                res.contactId = match.Id;
                res.firstName = match.FirstName;
                res.messageForAgent = 'Dealer verified. Greet them by first name.';
            } else {
                res.messageForAgent = 'This number is not registered as an active dealer. Only answer general product questions, and offer to connect with the sales team for registration.';
            }
            out.add(res);
        }
        return out;
    }

    @TestVisible
    private static String normalizePhone(String raw) {
        if (raw == null) return null;
        String digits = raw.replaceAll('[^0-9]', '');
        // keep last 10 digits for Indian mobile numbers (example normalization rule)
        return digits.length() > 10 ? digits.right(10) : digits;
    }
}
```

Agent configuration: map `messagingSessionId` input to the **MessagingSession context variable**; set agent variables from outputs; add filters so dealer-specific actions require `isVerified = true`. The `MessagingPlatformKey` format for WhatsApp includes the number with a prefix/country code **(verify the exact format in your org)**.

---

### Q26. How do you prevent the LLM from passing someone else's record ID?
**Difficulty:** 🔴

**Answer:**
1. **Bind** sensitive inputs (accountId, contactId) to **variables** set by verified actions, not LLM-filled.
2. **Re-check ownership** in the action: `WHERE Id = :orderId AND AccountId = :verifiedAccountId`.
3. Prefer **natural keys + scope** (order number + verified account) over raw record IDs.
4. Never expose Salesforce IDs in replies (reduces guessable surface).
5. Test adversarially: "Show me order 4513" where 4513 belongs to another dealer → expect "not found".

---

### Q27. How do you prevent SOQL injection in agent actions?
**Difficulty:** 🟡

**Answer:**
LLM-filled inputs are **untrusted user input**. Use **bind variables** in static SOQL; for dynamic SOQL use `Database.queryWithBinds()` with a bind map; whitelist field/object names; `String.escapeSingleQuotes()` only as a last resort. Never let the LLM supply field names, operators, or raw WHERE clauses.

```apex
Map<String, Object> binds = new Map<String, Object>{ 'nameFilter' => '%' + productName + '%' };
List<Product2> products = Database.queryWithBinds(
    'SELECT Id, Name FROM Product2 WHERE Name LIKE :nameFilter AND IsActive = true LIMIT 5',
    binds, AccessLevel.USER_MODE);
```

---

## Part D - Agent API and Models API

### Q28. What is the Agent API?
**Difficulty:** 🟡

**Answer:**
A REST API to **converse with an Agentforce agent programmatically**: create a session, send messages, receive responses (sync or streamed), and end the session. Use it to embed agents in custom apps/portals/mobile, integrate with other platforms, or run agents server-to-server. It's hosted on `api.salesforce.com` (Einstein platform gateway) rather than your instance URL **(verify current base URL)**.

---

### Q29. How do you authenticate to the Agent API?
**Difficulty:** 🔴

**Answer:**
Per Salesforce docs at the time I used it **(verify in current release notes)**:
1. Create a **Connected App** (or **External Client App**) with OAuth enabled, scopes like `api`, `refresh_token, offline_access`, `chatbot_api`, `sfap_api`.
2. Enable **Client Credentials Flow** and set a **Run As** user; enable "Issue JSON Web Token (JWT)-based access tokens for named users" (required by the Einstein platform gateway in docs at the time).
3. Add the connected app to the agent's **Connections** (API connection) in Agent Builder.
4. Get a token:

```bash
curl -X POST "https://<MY_DOMAIN>.my.salesforce.com/services/oauth2/token" \
  -d "grant_type=client_credentials" \
  -d "client_id=<CONSUMER_KEY>" \
  -d "client_secret=<CONSUMER_SECRET>"
```

---

### Q30. Show the Agent API session lifecycle with example requests.
**Difficulty:** 🔴

**Answer:** *(illustrative; verify paths/fields in current docs)*

```bash
# 1. Start session
curl -X POST "https://api.salesforce.com/einstein/ai-agent/v1/agents/<AGENT_ID>/sessions" \
  -H "Authorization: Bearer <TOKEN>" -H "Content-Type: application/json" \
  -d '{
        "externalSessionKey": "6f1c1e2a-0d9a-4a3e-9d1f-1b2c3d4e5f60",
        "instanceConfig": { "endpoint": "https://<MY_DOMAIN>.my.salesforce.com" },
        "streamingCapabilities": { "chunkTypes": ["Text"] },
        "bypassUser": true
      }'
# -> { "sessionId": "...", "messages": [ { "type": "Inform", "message": "Hi, how can I help?" } ] }

# 2. Send a message (synchronous)
curl -X POST "https://api.salesforce.com/einstein/ai-agent/v1/sessions/<SESSION_ID>/messages" \
  -H "Authorization: Bearer <TOKEN>" -H "Content-Type: application/json" \
  -d '{ "message": { "sequenceId": 1, "type": "Text", "text": "Where is order 4512?" } }'

# 3. Streaming variant: POST .../sessions/<SESSION_ID>/messages/stream  with  Accept: text/event-stream

# 4. End session
curl -X DELETE "https://api.salesforce.com/einstein/ai-agent/v1/sessions/<SESSION_ID>" \
  -H "Authorization: Bearer <TOKEN>" -H "x-session-end-reason: UserRequest"
```

`<AGENT_ID>` is the Bot record ID (starts with `0Xx`). `sequenceId` increments per message.

---

### Q31. Synchronous vs streaming responses in Agent API?
**Difficulty:** 🟡

**Answer:**
- **Sync**: one HTTP response with the full agent reply - simpler; user waits.
- **Streaming (SSE)**: progress indicators and text chunks as they're generated, then an end event - better UX for chat UIs, more complex client code (handle event types, reconnection).

---

### Q32. How do you pass context/variables via the Agent API?
**Difficulty:** 🔴

**Answer:**
The session/message payload can include **variables** (e.g., context variables like a customer ID your app already authenticated) so actions can use them **(verify which variables are settable and the payload shape)**. Security caution: values sent by your server are only as trusted as your server's authentication - send them from a trusted backend, never directly from a browser where users can tamper.

---

### Q33. Agent API use cases and pitfalls?
**Difficulty:** 🟡

**Answer:**
Use cases: custom mobile app chat, partner portals not on Salesforce, voice bots (speech-to-text → Agent API → text-to-speech), batch evaluation harnesses, multi-agent orchestration where an external orchestrator calls Agentforce as a specialist agent.

Pitfalls: session management (timeouts), rate limits, consumption per session/action, identity propagation, handling escalation (no Omni-Channel UI - you must handle transfer messages), CORS (call from backend).

---

### Q34. What is the Models API and how do you call it?
**Difficulty:** 🟡

**Answer:**
Direct access to Salesforce-supported LLMs through the Trust Layer: generations, chat generations, embeddings, feedback. Available as Apex (`aiplatform.ModelsAPI`) and REST (`https://api.salesforce.com/einstein/platform/v1/models/{modelName}/generate` and similar **(verify)**). See file 02 Q33 for Apex sample. Use for embeddings, dynamic classification, or programmatic pipelines; prefer prompt templates when business users need to maintain prompts.

---

### Q35. How do you invoke an agent from Flow or Apex?
**Difficulty:** 🔴

**Answer:**
From Agentforce 2dx onward, Salesforce provided ways to run agents from automation (e.g., an invocable "AI Agent" action in Flow taking the agent API name and a user message, returning the agent response) to build **proactive/background agents** (e.g., triage new Cases) **(verify the exact action name and availability in current release notes)**. Apex can call it via `Invocable.Action` APIs if exposed as invocable.

Design caution: headless agents have no one to clarify ambiguity; validate outputs, limit actions, and log everything.

---

## Part E - Agentforce DX and Metadata

### Q36. What is Agentforce DX?
**Difficulty:** 🟡

**Answer:**
The pro-code toolset for agents: **`sf agent`** CLI commands (plugin-agent), metadata types, VS Code extensions, and later **Agent Script** authoring. Lets you:
- Generate an agent spec (YAML) from a description using AI (topics suggested).
- Create agents in an org from a spec.
- Retrieve/deploy agent metadata via source control.
- **Preview** (chat with) an agent from the terminal.
- Create and run **agent tests** (`AiEvaluationDefinition`) - CI-friendly.
- Activate/deactivate agents (newer CLI versions).

Command names have changed across versions (e.g., `sf agent generate spec` → `sf agent generate agent-spec`) - always check `sf agent --help` **(verify in current release notes)**.

---

### Q37. Which metadata types make up an agent?
**Difficulty:** 🔴

**Answer:**

| Metadata type | Represents |
|---|---|
| `Bot` / `BotVersion` | The agent record itself, versions, settings (shared with Einstein Bots infrastructure) |
| `GenAiPlannerBundle` (newer) / `GenAiPlanner` (older) | The planner/reasoning configuration linking the agent to its topics/actions |
| `GenAiPlugin` | A **topic** (classification description, scope, instructions, linked actions) |
| `GenAiFunction` | An **action** (references Flow/Apex/prompt, with input/output schema and descriptions) |
| `GenAiPromptTemplate` | Prompt templates used by actions |
| `AiEvaluationDefinition` | Agent tests (Testing Center) |
| `Flow`, `ApexClass`, `PermissionSet`, etc. | Dependencies |
| Agent Script authoring bundle (newer, e.g., `AiAuthoringBundle`) | Agent defined via Agent Script **(verify)** |

The CLI supports an **`Agent` pseudo-type** that retrieves the bot plus related planner/plugins/functions in one go **(verify in current CLI)**.

---

### Q38. GenAiPlanner vs GenAiPlannerBundle?
**Difficulty:** 🔴

**Answer:**
`GenAiPlanner` was the original metadata for the agent planner. Salesforce introduced **`GenAiPlannerBundle`** (around API v64 / Summer '25 **(verify)**) as a bundle-style type that can also contain agent-local definitions (e.g., topics/actions local to that agent, sometimes called "local actions") and became the recommended type for newer agents. Retrieving an older agent may give `GenAiPlanner`; newer ones `GenAiPlannerBundle`. Keep your API version consistent in `sfdx-project.json` to avoid confusion.

I'd answer honestly in an interview: "I know the planner moved to a bundle type in newer API versions; in my projects I retrieved with the `Agent` pseudo-type and let the CLI pull the right types for my API version."

---

### Q39. What does a GenAiPlugin (topic) look like in XML?
**Difficulty:** 🔴

**Answer:** *(illustrative; field names may differ by API version - retrieve a real one from your org to confirm)*

```xml
<?xml version="1.0" encoding="UTF-8"?>
<GenAiPlugin xmlns="http://soap.sforce.com/2006/04/metadata">
    <canEscalate>false</canEscalate>
    <description>Questions from dealers about orders they have already placed: status, dispatch,
        expected delivery. Not for new orders, returns, or complaints.</description>
    <developerName>Dealer_Order_Status</developerName>
    <genAiFunctions>
        <functionName>Verify_Dealer</functionName>
    </genAiFunctions>
    <genAiFunctions>
        <functionName>Get_Order_Status</functionName>
    </genAiFunctions>
    <genAiPluginInstructions>
        <description>Always run Verify Dealer before Get Order Status if the dealer is not yet verified.</description>
        <developerName>instruction_verify_first</developerName>
        <language>en_US</language>
        <masterLabel>instruction_verify_first</masterLabel>
    </genAiPluginInstructions>
    <genAiPluginInstructions>
        <description>If the order number is missing, ask the dealer for it.</description>
        <developerName>instruction_ask_number</developerName>
        <language>en_US</language>
        <masterLabel>instruction_ask_number</masterLabel>
    </genAiPluginInstructions>
    <language>en_US</language>
    <masterLabel>Dealer Order Status</masterLabel>
    <pluginType>Topic</pluginType>
    <scope>Your job is only to look up existing orders for the verified dealer. You cannot
        modify, cancel, or create orders.</scope>
</GenAiPlugin>
```

---

### Q40. What does a GenAiFunction (action) look like?
**Difficulty:** 🔴

**Answer:** *(illustrative)*
A `GenAiFunction` is a folder containing the function XML plus **input/output JSON schemas** (with `lightning:` type annotations and descriptions):

```
genAiFunctions/
  Get_Order_Status/
    Get_Order_Status.genAiFunction-meta.xml
    input/schema.json
    output/schema.json
```

```xml
<GenAiFunction xmlns="http://soap.sforce.com/2006/04/metadata">
    <description>Looks up status and expected delivery date of an existing order for the verified dealer.</description>
    <invocationTarget>GetOrderStatusAction</invocationTarget>
    <invocationTargetType>apex</invocationTargetType>
    <isConfirmationRequired>false</isConfirmationRequired>
    <masterLabel>Get Order Status</masterLabel>
</GenAiFunction>
```

```json
{
  "required": ["orderNumber", "dealerAccountId"],
  "unevaluatedProperties": false,
  "properties": {
    "orderNumber": {
      "title": "Order Number",
      "description": "The order number the dealer is asking about. Ask if missing.",
      "lightning:type": "lightning__textType",
      "lightning:isPII": false,
      "copilotAction:isUserInput": true
    }
  },
  "lightning:type": "lightning__objectType"
}
```

The JSON schema keys shown are what I've seen in retrieved metadata; treat as version-dependent.

---

### Q41. How do you retrieve and deploy an agent with the CLI?
**Difficulty:** 🟡

**Answer:**

```bash
# Retrieve an agent and its dependencies (pseudo-type "Agent" - verify support in your CLI version)
sf project retrieve start --metadata "Agent:Dealer_Support_Agent" --target-org dev

# Or explicitly
sf project retrieve start \
  --metadata "Bot:Dealer_Support_Agent" \
  --metadata "GenAiPlannerBundle:Dealer_Support_Agent" \
  --metadata "GenAiPlugin:Dealer_Order_Status" \
  --metadata "GenAiFunction:Get_Order_Status" \
  --target-org dev

# Deploy to UAT with dependencies and run Apex tests
sf project deploy start \
  --source-dir force-app/main/default \
  --target-org uat \
  --test-level RunSpecifiedTests \
  --tests GetOrderStatusActionTest --tests VerifyDealerActionTest

# Activate the agent if your CLI supports it (verify)
sf agent activate --api-name Dealer_Support_Agent --target-org uat
```

Order of dependencies: custom fields/objects → Apex/Flows → permission sets → prompt templates → GenAiFunction → GenAiPlugin → planner → Bot. The deploy engine handles most ordering in one deployment if all are included.

---

### Q42. How do you generate an agent from a spec with the CLI?
**Difficulty:** 🟡

**Answer:** *(command names per 2025 CLI; verify)*

```bash
# 1. Generate a spec YAML using AI from a description
sf agent generate agent-spec \
  --type customer \
  --role "Answers dealer questions about orders and products on WhatsApp" \
  --company-name "ABC Foods" \
  --company-description "FMCG manufacturer selling through a dealer network" \
  --output-file specs/dealerAgent.yaml

# 2. Edit the YAML (topics: name + description), then create the agent in the org
sf agent create --spec specs/dealerAgent.yaml --name "Dealer Support Agent" \
  --api-name Dealer_Support_Agent --target-org dev

# 3. Chat with it locally
sf agent preview --api-name Dealer_Support_Agent --target-org dev
```

The generated agent has topics; you still attach real actions (your Apex/Flows) and refine instructions.

---

### Q43. How do you run agent tests from the CLI / CI?
**Difficulty:** 🔴

**Answer:**

```bash
# Generate a test spec YAML (utterances, expected topic/actions/outcome)
sf agent generate test-spec --output-file specs/dealerAgent-testSpec.yaml

# Create the AiEvaluationDefinition in the org from the spec
sf agent test create --spec specs/dealerAgent-testSpec.yaml --api-name Dealer_Agent_Tests --target-org uat

# Run tests and wait for results; output formats like junit for CI
sf agent test run --api-name Dealer_Agent_Tests --wait 10 --result-format junit --target-org uat
sf agent test results --job-id <JOB_ID> --target-org uat
```

Example test spec (shape):
```yaml
name: Dealer Agent Tests
subjectType: AGENT
subjectName: Dealer_Support_Agent
testCases:
  - utterance: "Where is my order 4512?"
    expectedTopic: Dealer_Order_Status
    expectedActions: [Verify_Dealer, Get_Order_Status]
    expectedOutcome: "The agent shares the order status and expected delivery date."
  - utterance: "Tell me a joke about cricket"
    expectedTopic: Off_Topic
    expectedActions: []
    expectedOutcome: "The agent politely declines and offers help with orders or products."
```

CI: GitHub Actions job authenticates (JWT), deploys to a scratch/sandbox org, runs Apex tests, then runs agent tests; fail the build on threshold (e.g., <95% topic accuracy) **(verify available result fields)**. Note agent tests consume LLM credits.

---

### Q44. What are the deployment gotchas for agents?
**Difficulty:** 🔴

**Answer:**
- **Agent user** is org-specific - needs creation/assignment in each org; Bot metadata references it.
- **Active agents** may need deactivation before deploying changes **(verify)**.
- **Channel connections** (Messaging channel, Omni flow, Embedded Service) are separate metadata/configuration; WhatsApp channel linking to Meta is manual per org.
- **Data Cloud** artifacts (Data Library, search index, retriever) are not ordinary metadata; recreate or use Data Kits.
- **Knowledge** content (articles) is data, not metadata.
- **Org-specific IDs** in metadata (record types, queues) - use API names.
- API version mismatch (GenAiPlanner vs Bundle).
- Permission sets for agent user and builders.
- Re-run agent tests post-deploy (behavior can differ with org data).

---

### Q45. How do you package an agent for AppExchange / ISV?
**Difficulty:** 🔴

**Answer:**
Salesforce supports packaging agent components (topics, actions, prompt templates) in **managed 2GP packages**, and the CLI provides `sf agent generate template` to create a **BotTemplate**-style agent template from an existing agent for packaging **(verify in current release notes)**. Subscribers then create agents from the template. AgentExchange (Agentforce 3) is the marketplace for agent components. Considerations: namespace, subscriber-editable instructions, permission sets shipped, Data Cloud dependencies via data kits.

---

## Part F - Advanced Patterns

### Q46. How do you build custom UI for agent responses (rich output)?
**Difficulty:** 🔴

**Answer:**
Salesforce introduced **Lightning Types** (custom types with schema + renderer LWCs) to render action inputs/outputs as rich UI (cards, lists, forms) in supported surfaces (e.g., Lightning Experience, Messaging for In-App and Web enhanced chat v2) **(verify in current release notes)**. On WhatsApp, rich UI is limited to WhatsApp-supported formats (text, quick replies/list messages via messaging components) - so plain, well-formatted text is often the safest.

---

### Q47. How do you log/observe what your actions are doing?
**Difficulty:** 🟡

**Answer:**
- Custom logging framework (e.g., Nebula Logger or custom `Agent_Action_Log__c` via Platform Events so logs persist even on rollback) with session ID/correlation ID, action name, duration, outcome code - **no PII** or masked.
- Agent session tracing (Data Cloud) and event logs for the LLM side.
- Debug logs on the agent user for deep dives.
- Dashboards: action success rate, avg duration, top error codes.

```apex
public with sharing class AgentLog {
    public static void log(String action, String sessionId, String outcome, Long ms) {
        EventBus.publish(new Agent_Action_Event__e(
            Action__c = action, Session_Id__c = sessionId, Outcome__c = outcome, Duration_Ms__c = ms));
    }
}
```

---

### Q48. How would you make an action idempotent?
**Difficulty:** 🔴

**Answer:**
LLMs may call an action twice (retries, user repeats "yes"). For create actions:
- Use an **idempotency key** (session ID + hash of key inputs) stored on the record (unique external ID field) → upsert instead of insert.
- Check for a recent duplicate (same account, category, order, last 10 minutes) and return the existing case number.
- Require confirmation for side effects.

```apex
String key = sessionId + '|' + category + '|' + orderNumber;
Case c = new Case(Agent_Idempotency_Key__c = EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(key))), ...);
Database.upsert(c, Case.Agent_Idempotency_Key__c, false, AccessLevel.USER_MODE);
```

---

### Q49. How do you handle long-running work started by an agent?
**Difficulty:** 🔴

**Answer:**
Don't block the conversation. The action enqueues a **Queueable/Batch/Platform Event**, returns immediately with a reference ("Your report request is RQ-001; I'll notify you when ready"). Completion notifies the user through the channel (e.g., WhatsApp approved template message, email, Slack message, or a case update). Track status in a custom object so a later "status of RQ-001?" can be answered by a lookup action.

---

### Q50. Code review: what's wrong with this agent action?
**Difficulty:** 🟡

```apex
public without sharing class OrderAction {
    @InvocableMethod(label='Order')
    public static List<String> run(List<String> ids) {
        List<String> out = new List<String>();
        for (String i : ids) {
            Order o = [SELECT Id, Status, Account.Name, Account.Credit_Limit__c FROM Order WHERE Id = :i];
            out.add(JSON.serialize(o));
        }
        return out;
    }
}
```

**Answer:**
1. `without sharing` + no USER_MODE → bypasses all security; any order visible.
2. Takes a raw **record Id** from the LLM → user can request other dealers' orders.
3. **SOQL in loop**.
4. Query throws `QueryException` if no row → unhandled exception to the agent.
5. Leaks **credit limit** and full JSON with IDs to the LLM/user.
6. Label "Order" and **no description** → poor action selection; inputs undocumented.
7. Returns serialized sObject JSON → noisy for the LLM.

Fix: see Q2 (with sharing, USER_MODE, natural key + verified account, bulk query, structured outputs, descriptions, error handling).

---

*Previous: [02-Prompt-Builder-and-Prompt-Engineering.md](02-Prompt-Builder-and-Prompt-Engineering.md) · Next: [04-Knowledge-RAG-and-Data-Cloud.md](04-Knowledge-RAG-and-Data-Cloud.md)*
