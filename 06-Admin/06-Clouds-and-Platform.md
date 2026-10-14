# 06 – Clouds & Platform Fundamentals

> Audience: Salesforce Developer (~2.3 yrs) preparing for 3+ yr roles. Covers Sales, Service, Experience, Education Cloud basics, and platform architecture. Items depending on release or licensing are flagged "(verify in current release notes)". Tags: **[Basic]** **[Intermediate]** **[Advanced]**.

---

## Table of Contents

1. [Sales Cloud](#1-sales-cloud) – Q1–Q10
2. [Service Cloud](#2-service-cloud) – Q11–Q20
3. [Experience Cloud](#3-experience-cloud) – Q21–Q25
4. [Education Cloud Basics](#4-education-cloud-basics) – Q26–Q28
5. [Platform Architecture](#5-platform-architecture) – Q29–Q35

---

## 1. Sales Cloud

### Q1. Explain the Lead -> Opportunity lifecycle and what happens on lead conversion. [Basic]
A Lead is an unqualified prospect. On **conversion** Salesforce creates (or matches to existing) an **Account**, **Contact**, and optionally an **Opportunity**, maps standard and custom fields via lead field mapping, moves activities/campaign history to the new records, and marks the lead converted (read-only, with ConvertedAccountId/ContactId/OpportunityId populated). Converted leads can't be reconverted.
Settings: lead statuses with "Converted" flag, "Don't create opportunity", merge into existing account/contact, and Person Accounts differ (a lead converts into a Person Account if enabled).
**Follow-up:** In Apex use `Database.convertLead` with a `LeadConvert` object; in Flow, conversion usually needs an Apex invocable action wrapping `Database.convertLead` (verify current native Flow options).

### Q2. How do you customise lead conversion field mapping? [Intermediate]
Setup -> Object Manager -> Lead -> Fields & Relationships -> **Map Lead Fields**. Only custom fields can be mapped to custom fields on Account, Contact, Opportunity; data type must be compatible. Mapping applies to the conversion only, not later edits.

### Q3. What are Opportunity Stages, Probability, and Forecast Categories? [Basic]
Stage = position in sales process; each stage has a default **probability** and a **forecast category** (Pipeline, Best Case, Commit, Closed, Omitted). Closed Won / Closed Lost are terminal. Use Sales Paths and validation rules/flow to enforce stage-based required fields.

### Q4. How does Collaborative Forecasting work? [Intermediate]
Forecasts roll up Opportunity amounts (or Quantity, Product revenue, or Opportunity Splits) by period, forecast category, and the **forecast hierarchy** (based on role hierarchy, or territory hierarchy with Enterprise Territory Management). Reps can adjust their own forecast; managers adjust subordinates' totals. Forecast types are configured per field (Revenue/Quantity/Splits/Product families). Users need the "Allow Forecasting" checkbox. Quota is loaded per user per period.

### Q5. Products, Price Books, and PricebookEntries: how are they related? [Basic]
- **Product2**: what you sell.
- **Pricebook2**: a list of prices. Every org has a **Standard Price Book**; custom price books serve segments or regions.
- **PricebookEntry**: junction of Product2 + Pricebook2 + currency, holding UnitPrice. A product must be in the Standard Price Book before being added to a custom one.
- **OpportunityLineItem**: product on an opportunity. The Opportunity has one price book; changing it removes existing line items.
Multi-currency creates one entry per currency.

### Q6. What are Opportunity Teams, Splits, and Account Teams? [Intermediate]
Teams share record access with additional users in defined roles. **Opportunity Splits** divide credit (revenue splits sum to 100%, overlay splits can exceed it) for commission/forecast. Splits must be enabled, and affect forecasts only if the forecast type is configured to use them.

### Q7. How does Salesforce handle lead assignment and duplicate prevention? [Intermediate]
**Lead assignment rules** (ordered rule entries with criteria -> user or queue) trigger on creation via web-to-lead, API with header, or checkbox. **Duplicate rules + matching rules** detect duplicates on create/edit (alert/block/report) and the Lead/Contact/Account **merge** tools resolve them. Territory management or Flow-based round-robin handle complex routing.

### Q8. Web-to-Lead vs Salesforce-to-Salesforce vs API lead capture? [Basic]
Web-to-Lead: HTML form posts to Salesforce (limit 500 leads/day; verify). Marketing tools (Pardot/Account Engagement, Marketing Cloud) push leads via connectors. APIs (REST/Bulk) suit system integrations. Always combine with captcha, validation, and duplicate rules.

### Q9. What is Einstein / Agentforce value in Sales Cloud? [Intermediate]
Predictive lead and opportunity scoring, activity capture, conversation insights, and Agentforce for Sales agents that draft emails, summarise records, and update pipeline using grounded CRM data. Requires licensing and Data Cloud features for some capabilities (verify in current release notes). If you led the Agentforce practice, tie this to your experience: [specific use case, agent topics/actions built, guardrails, outcome].

### Q10. How would you design an approval for high-discount opportunities? [Intermediate]
Use Flow Approvals / Approval Process: entry criteria Discount__c > threshold, approvers by role/manager hierarchy, record locking during approval, outcome field updates and email alerts, recall action. Add reporting on approval times. Detail in file 03 (Flows).

---

## 2. Service Cloud

### Q11. How do Cases flow through Service Cloud? [Basic]
Channels (email-to-case, web-to-case, phone via CTI, chat/messaging, Experience Cloud) create Cases -> **assignment rules** or Omni-Channel route them to queues/agents -> agents work in the Service Console, using Knowledge, macros, quick text -> escalation rules/entitlements enforce SLAs -> closure with survey/CSAT.

### Q12. Assignment rules vs Escalation rules vs Auto-response rules? [Basic]
Assignment: who owns a new/updated case. Escalation: time-based re-assign/notify when a case isn't resolved in time (based on business hours). Auto-response: email reply to the customer on creation. All use ordered rule entries with criteria.

### Q13. What is Omni-Channel and how does routing work? [Intermediate]
Omni-Channel pushes work items (Cases, Leads, Chats, custom objects) to agents based on **capacity** and **presence**. Components: Service Channels (object -> channel), Routing Configurations (priority, size/capacity units, model: Least Active / Most Available), Queues, Presence Statuses and Configurations, and the Omni-Channel utility. **Omni-Channel Flow** routing (Route Work action) enables skills-based and conditional routing; **Skills-Based Routing** matches required skills to agents with those skills. Capacity: each work item consumes units from an agent's total.

### Q14. What are Entitlements and Milestones? [Intermediate]
**Entitlements** define the support level a customer is owed (attached to Account/Contact/Asset/Service Contract). **Entitlement Processes** have **Milestones** (e.g. First Response in 1 hour, Resolution in 8 hours) with time triggers (warning/violation actions). **Business Hours** drive the clock; milestones can be completed via criteria or Flow. Cases show a milestone timer in the console. Reports use "Milestone Status".

### Q15. How does Salesforce Knowledge work? [Intermediate]
Lightning Knowledge uses the `Knowledge__kav` object (article versions) with record types for article types, data categories for taxonomy/visibility, and a publishing lifecycle (Draft -> In Review -> Published -> Archived). Agents attach articles to cases; customers read them via Experience Cloud or search. Articles use **Knowledge users** (feature license) and roles (author, publisher). Channels control visibility (Internal, Customer, Partner, Public).

### Q16. What is Messaging (Enhanced Messaging) in Service Cloud? [Intermediate]
Messaging for In-App and Web (via Embedded Service / Messaging channels), SMS, WhatsApp, Facebook Messenger. It creates a **MessagingSession** linked to a MessagingEndUser, routed through Omni-Channel; supports bots (Einstein Bots / Agentforce service agents) with handoff. Configure channel -> deployment (site embed) -> routing -> pre-chat forms. (Product names have been evolving: verify the current naming in release notes.)

### Q17. Email-to-Case: On-Demand vs Email Routing? [Basic]
**On-Demand Email-to-Case** is the Salesforce-hosted service: customer emails go to a Salesforce-generated address, auto-forwarded from your support address. Original (desktop) Email-to-Case uses an agent installed behind the firewall (legacy). Threading uses a case thread ID/ref ID in the subject/body.

### Q18. Case Teams, Case Contact Roles, and Case Hierarchy? [Basic]
Case Teams: additional people with roles. Contact Roles: related contacts. Parent Case hierarchy groups related incidents (major incident). Lookup field `ParentId`.

### Q19. What KPIs would you track for a service org and how in Salesforce? [Intermediate]
First Response Time, Resolution Time, SLA compliance (milestones), backlog/aging, reopen rate, CSAT. Reports with Case history and milestone objects; Dashboards; Service Intelligence / CRM Analytics for deeper views.

### Q20. Scenario: Premium customers must get a 1-hour first response. How? [Advanced]
Create Entitlement for premium Accounts; Entitlement Process with a 60-minute "First Response" milestone, business hours aligned to the support contract; Flow auto-links entitlement to new Cases; warning action at 45 minutes (notify the queue manager), violation action escalates/changes owner; Omni-Channel priority raised for premium cases; completion criteria = first outbound email or status change.

---

## 3. Experience Cloud

### Q21. What is Experience Cloud and what use cases does it serve? [Basic]
Branded portals/sites for external users (customers, partners, members): self-service help center, partner portal, customer community, commerce front. Built with **LWR** or **Aura** templates (LWR is newer, faster, and preferred for new builds; verify feature parity), Experience Builder, and Salesforce data exposed via objects and Apex.

### Q22. Which external licences exist and how do they differ? [Intermediate]
Customer Community (high-volume, no role hierarchy), Customer Community Plus (roles, sharing sets and more access), Partner Community (leads/opps/accounts, role hierarchy), External Apps / Login-based variants. Licence names and bundles change; verify current offerings. High-volume users cannot use sharing rules; they use **sharing sets** and share groups instead.

### Q23. How do you secure data for external users? [Advanced]
- Org-wide default **External** access set to Private for objects.
- Sharing sets (match User's Contact/Account to record), share groups, criteria-based sharing for roles.
- Guest user: tight profile, guest sharing rules; never expose sensitive data (guest access is locked down by default since Winter '21).
- Apex `with sharing`, CRUD/FLS checks; avoid exposing records through `without sharing` controllers.
- Audit page access, restrict API enabled, enable login MFA/SSO.

### Q24. How do users log in and how can you extend it? [Intermediate]
Username/password, social login (OAuth auth providers), SAML SSO, passwordless/email/MFA, custom login handlers (Apex `Auth.RegistrationHandler`), and self-registration. Branding via login page customisation.

### Q25. LWC in Experience Cloud: what must you remember? [Advanced]
Expose with `lightning__CommunityPage` and `lightning__CommunityDefault` targets in meta XML; Apex methods are accessible to the guest/external profile only if the class is granted in the profile/permission set. LWR sites have different CSP/Lightning Locker (LWS) behavior and performance via CDN caching. Use `@salesforce/user/Id`, `@salesforce/community/basePath`.

---

## 4. Education Cloud Basics

> **Uncertainty flag:** Education Cloud's data model and product names have changed several times (Higher Ed Data Architecture / EDA vs the newer Education Cloud platform-native model). Treat the points below as conceptual; verify object names and capabilities in current Salesforce documentation before quoting them in an interview.

### Q26. What is Education Cloud and who uses it? [Basic]
A Salesforce industry solution for universities and K-12 organisations: recruiting and admissions, student success, advising, advancement/fundraising, and a unified student/alumni view. Targets the student lifecycle: prospect -> applicant -> student -> alumnus.

### Q27. How does the Education Cloud data model differ from the standard CRM model? [Intermediate]
Historically **EDA (Education Data Architecture)** used the Account model: a Contact belongs to a business "Administrative Account", with Academic Programs, Courses, Terms, Course Connections, and Affiliations. The newer Education Cloud direction uses a more platform-native model (verify current objects). Core idea in either: model students, programs, terms, enrolments, and relationships as first-class objects rather than overloading Opportunities.

### Q28. How would you approach an Education Cloud implementation? [Intermediate]
Discovery of institutional processes (admissions funnel, advising, financial aid interface), map to Salesforce objects, data migration from SIS (Student Information System) via integration (MuleSoft/APIs), Experience Cloud for applicant/student portals, strict privacy (FERPA/GDPR) with field security and sharing. State honestly if you have only conceptual exposure: [your level of hands-on experience].

---

## 5. Platform Architecture

### Q29. What does multi-tenancy mean and why do governor limits exist? [Basic]
Many customers (tenants) share the same infrastructure, application servers, and database instance, with logically isolated data. To keep one tenant from monopolising shared resources, Salesforce enforces **governor limits** (SOQL queries per transaction, DML rows, CPU time, heap, callouts, etc.). Code must be bulkified and efficient because resources are shared.

### Q30. What is metadata-driven architecture? [Intermediate]
Everything customer-specific (objects, fields, page layouts, code, flows) is stored as **metadata** in the platform's data dictionary, not as physical tables per customer. The runtime engine interprets metadata to build the UI, enforce rules, and query data. Data lives in large shared tables with generic columns (tenant ID + flex columns), and virtual "tables" are materialised by metadata. Benefits: customisation without code deployment, upgrades without breaking tenants, and the Metadata API/UI-API operate on this layer.

### Q31. What is the Salesforce Platform "stack" at a high level? [Intermediate]
Infrastructure -> multitenant kernel (Force.com platform) -> metadata, data, and security services -> APIs (REST, SOAP, Bulk, Pub/Sub, GraphQL) -> developer experiences (Apex, LWC, Flow) -> apps (clouds). Mention Lightning Platform and Hyperforce as the infra layer.

### Q32. What is Hyperforce? [Intermediate]
Hyperforce is Salesforce's re-architecture of the platform to run on **public cloud infrastructure** (AWS, Azure, Google Cloud, depending on region). It provides data residency in region, elastic scalability, and built-in security/availability zones. Customers are migrated to Hyperforce instances; endpoints and IPs may change, so allowlists, Connected App URLs, and integrations need review. Not a new product to configure; migration is planned by Salesforce with the customer.

### Q33. What are the three releases each year and how should you prepare? [Basic]
Spring, Summer, Winter (Winter '27 is the one landing around October 2026; verify the dates). Sandboxes are upgraded ahead of production (preview), release notes published beforehand. Prepare: review release notes for your clouds, run regression tests in a preview sandbox, check **Release Updates** (critical updates) and API version retirements, and communicate changes to users. Features can be toggled via release updates enforced at set dates.

### Q34. What are Salesforce API versions and why do they matter? [Intermediate]
Each release adds an API version (e.g. Winter '27 is about v68.0; verify). Code and metadata specify an `apiVersion`. Old versions (below v31/21 historically) are retired over time, breaking integrations that rely on them. Keep components on a recent, tested version and avoid mass upgrades without regression.

### Q35. How would you explain the Salesforce "trust" and security layers? [Intermediate]
Trust (availability, security, performance) is the top value. Layers: infrastructure/network, org-level (login IP ranges, MFA, session settings), object (profile/permission sets), field (FLS), record (OWD, roles, sharing rules), and platform encryption (Shield). Transparency at status.salesforce.com. Link to file 02 for detail.

---

## Quick Revision
- Lead conversion -> Account + Contact + (Opportunity); mapping via Map Lead Fields.
- Product2 + Pricebook2 + PricebookEntry; Standard Price Book first.
- Omni-Channel = capacity + presence + routing config/flow.
- Entitlement Process -> Milestones -> time triggers.
- Experience Cloud external OWD + sharing sets; lock down guest.
- Multi-tenancy -> governor limits; metadata drives everything.
- Hyperforce = Salesforce on public cloud; three releases a year.
