# 04 - Knowledge, RAG, and Data Cloud

> **Accuracy note:** RAG in Salesforce moved quickly from "Knowledge search" to Data Cloud-powered vector/hybrid search with **Agentforce Data Library**. Setup screens, supported file types, size limits, embedding models, and sync behavior are **release-dependent (verify in current release notes)**. I deliberately avoid quoting numeric limits.

**Difficulty tags:** 🟢 Basic · 🟡 Intermediate · 🔴 Advanced

---

## Table of Contents

**Part A - RAG Concepts**
- [Q1. What is RAG and why do agents need it?](#q1-what-is-rag-and-why-do-agents-need-it)
- [Q2. Explain the RAG pipeline end to end.](#q2-explain-the-rag-pipeline-end-to-end)
- [Q3. What are embeddings and vector search?](#q3-what-are-embeddings-and-vector-search)
- [Q4. Keyword vs vector vs hybrid search?](#q4-keyword-vs-vector-vs-hybrid-search)
- [Q5. RAG vs fine-tuning vs long context?](#q5-rag-vs-fine-tuning-vs-long-context)
- [Q6. Structured vs unstructured grounding in Salesforce?](#q6-structured-vs-unstructured-grounding-in-salesforce)

**Part B - Salesforce Knowledge and Data Library**
- [Q7. What is Salesforce Knowledge?](#q7-what-is-salesforce-knowledge)
- [Q8. What is Agentforce Data Library (ADL)?](#q8-what-is-agentforce-data-library-adl)
- [Q9. Knowledge vs Data Library - what's the difference and when to use which?](#q9-knowledge-vs-data-library---whats-the-difference-and-when-to-use-which)
- [Q10. What happens behind the scenes when you create a Data Library?](#q10-what-happens-behind-the-scenes-when-you-create-a-data-library)
- [Q11. How does the "Answer Questions with Knowledge" action work?](#q11-how-does-the-answer-questions-with-knowledge-action-work)
- [Q12. How do you configure Knowledge for agent use?](#q12-how-do-you-configure-knowledge-for-agent-use)
- [Q13. How do you upload files to a Data Library?](#q13-how-do-you-upload-files-to-a-data-library)
- [Q14. How do citations work?](#q14-how-do-citations-work)
- [Q15. How do you control which articles a Service Agent can use?](#q15-how-do-you-control-which-articles-a-service-agent-can-use)

**Part C - Data Cloud Search Indexes and Retrievers**
- [Q16. What is a search index in Data Cloud?](#q16-what-is-a-search-index-in-data-cloud)
- [Q17. What is chunking and how do you choose a strategy?](#q17-what-is-chunking-and-how-do-you-choose-a-strategy)
- [Q18. Which embedding model is used?](#q18-which-embedding-model-is-used)
- [Q19. What is a retriever?](#q19-what-is-a-retriever)
- [Q20. When would you build a custom retriever?](#q20-when-would-you-build-a-custom-retriever)
- [Q21. How do you use a retriever in a prompt template?](#q21-how-do-you-use-a-retriever-in-a-prompt-template)
- [Q22. How do you query a vector index directly?](#q22-how-do-you-query-a-vector-index-directly)
- [Q23. What are UDLOs/UDMOs (unstructured data objects)?](#q23-what-are-udlosudmos-unstructured-data-objects)
- [Q24. How do you bring in content from SharePoint, Google Drive, S3, or websites?](#q24-how-do-you-bring-in-content-from-sharepoint-google-drive-s3-or-websites)
- [Q25. What is reranking and why does it help?](#q25-what-is-reranking-and-why-does-it-help)

**Part D - Designing a Knowledge Repository**
- [Q26. How did you design the knowledge repository (20+ documents) for the dealer agent?](#q26-how-did-you-design-the-knowledge-repository-20-documents-for-the-dealer-agent)
- [Q27. How should documents be written for RAG?](#q27-how-should-documents-be-written-for-rag)
- [Q28. How do you handle tables, PDFs, and scanned documents?](#q28-how-do-you-handle-tables-pdfs-and-scanned-documents)
- [Q29. How do you handle multiple languages in knowledge?](#q29-how-do-you-handle-multiple-languages-in-knowledge)
- [Q30. How do you handle region- or segment-specific content?](#q30-how-do-you-handle-region--or-segment-specific-content)
- [Q31. How do you keep knowledge fresh?](#q31-how-do-you-keep-knowledge-fresh)
- [Q32. How do you handle conflicting documents?](#q32-how-do-you-handle-conflicting-documents)

**Part E - Hallucination Reduction and Quality**
- [Q33. What causes hallucinations in RAG systems?](#q33-what-causes-hallucinations-in-rag-systems)
- [Q34. What techniques reduce hallucinations in Agentforce?](#q34-what-techniques-reduce-hallucinations-in-agentforce)
- [Q35. How do you evaluate retrieval quality?](#q35-how-do-you-evaluate-retrieval-quality)
- [Q36. How do you evaluate answer quality?](#q36-how-do-you-evaluate-answer-quality)
- [Q37. The agent answers correctly in preview but wrongly in production. Why?](#q37-the-agent-answers-correctly-in-preview-but-wrongly-in-production-why)
- [Q38. The agent says "I don't know" for things that are in the knowledge base. How do you debug?](#q38-the-agent-says-i-dont-know-for-things-that-are-in-the-knowledge-base-how-do-you-debug)
- [Q39. When should the agent NOT use RAG?](#q39-when-should-the-agent-not-use-rag)

**Part F - Data Cloud Fundamentals for Agentforce**
- [Q40. What Data Cloud concepts does an Agentforce developer need?](#q40-what-data-cloud-concepts-does-an-agentforce-developer-need)
- [Q41. How can agents use structured Data Cloud data (profiles, insights)?](#q41-how-can-agents-use-structured-data-cloud-data-profiles-insights)
- [Q42. What are the cost implications of RAG in Data Cloud?](#q42-what-are-the-cost-implications-of-rag-in-data-cloud)
- [Q43. Security of RAG content - what can go wrong?](#q43-security-of-rag-content---what-can-go-wrong)

---

## Part A - RAG Concepts

### Q1. What is RAG and why do agents need it?
**Difficulty:** 🟢

**Answer:**
**Retrieval-Augmented Generation**: at query time, **retrieve** relevant pieces of your content and **augment** the prompt with them so the LLM **generates** an answer grounded in that content.

Agents need it because:
- LLMs don't know your private, current information (schemes, policies, product specs).
- Retraining/fine-tuning for each content change is impractical.
- RAG gives **traceability** (citations) and **freshness** (update the doc, not the model).
- It reduces hallucination by constraining the answer to sources.

---

### Q2. Explain the RAG pipeline end to end.
**Difficulty:** 🟡

**Answer:**

```
INGESTION (offline / on change)
 Source (Knowledge articles, PDFs, HTML, Drive...) 
    ──► Extract text ──► Chunk (passages) ──► Embed (vector per chunk) ──► Store in index (+ metadata)

QUERY (online, per question)
 User question ──► (optional rewrite) ──► Embed query ──► Similarity / hybrid search ──► Top-K chunks
    ──► (optional rerank / filter by metadata) ──► Prompt: instructions + chunks + question
    ──► LLM ──► Answer (+ citations) ──► Trust Layer checks ──► User
```

In Salesforce: Data Cloud handles ingestion (data streams, chunking, vectorization, search index); **retrievers** handle the query side; **prompt templates/Answer Questions with Knowledge** do augmentation and generation; Trust Layer wraps the LLM call.

---

### Q3. What are embeddings and vector search?
**Difficulty:** 🟢

**Answer:**
An **embedding** is a numeric vector (hundreds-thousands of dimensions) representing the meaning of text; semantically similar texts have nearby vectors. **Vector search** finds chunks whose vectors are closest (e.g., cosine similarity) to the question's vector - matching **meaning**, not exact words: "When will my stuff arrive?" matches "Delivery timelines for orders".

---

### Q4. Keyword vs vector vs hybrid search?
**Difficulty:** 🟡

**Answer:**

| | Keyword (lexical, BM25-like) | Vector (semantic) | Hybrid |
|---|---|---|---|
| Matches | Exact terms | Meaning | Both |
| Strength | SKUs, codes, names, rare terms | Paraphrases, natural questions | Robust across both |
| Weakness | Synonyms, phrasing | Exact codes ("BIS-100G"), numbers | More complex, tuning |

Data Cloud supports **vector** and **hybrid** search indexes **(verify in current release notes)**. For FMCG product catalogs with SKU codes + natural questions, **hybrid** is generally the better choice.

---

### Q5. RAG vs fine-tuning vs long context?
**Difficulty:** 🟡

**Answer:**
- **RAG**: best for frequently changing factual knowledge, citations, access control per document.
- **Fine-tuning**: teaches style/format/domain behavior; poor for frequently changing facts; costly; no per-user access control.
- **Long context (stuff everything)**: simple for small corpora but expensive, slower, and accuracy can drop with irrelevant text.

In Salesforce, RAG via Data Cloud + prompt templates is the native pattern; fine-tuning is out of scope for most implementations (BYOLLM could use a fine-tuned model).

---

### Q6. Structured vs unstructured grounding in Salesforce?
**Difficulty:** 🟢

**Answer:**
- **Structured** (records/fields): orders, cases, accounts → use **actions** (Flow/Apex/SOQL) and merge fields; deterministic, exact.
- **Unstructured** (articles, PDFs, policies, transcripts): → **RAG** via Knowledge/Data Library/retrievers.

Rule: "What's the status of my order?" → structured action. "What's the return policy for damaged goods?" → RAG. Many conversations need both.

---

## Part B - Salesforce Knowledge and Data Library

### Q7. What is Salesforce Knowledge?
**Difficulty:** 🟢

**Answer:**
Lightning Knowledge stores articles as records of the `Knowledge__kav` object (article versions) with record types, data categories for visibility, publishing lifecycle (Draft → Published → Archived), versioning, and channels (internal app, customer, partner, public knowledge base). Agents and service reps can search and use articles; Agentforce uses them as a RAG source.

---

### Q8. What is Agentforce Data Library (ADL)?
**Difficulty:** 🟡

**Answer:**
A Setup feature (Setup → **Agentforce Data Library**) that lets you create a library of grounding content for agents without manually configuring Data Cloud. A library's data source can be **Salesforce Knowledge** or **uploaded files** (and other sources added over time **(verify in current release notes)**). On creation, Salesforce **automatically provisions** the Data Cloud pipeline (ingestion, chunking, vectorization, search index, and a **retriever**), and you can then attach the library to an agent so **Answer Questions with Knowledge** uses that retriever.

Introduced around Agentforce 2.0 (late 2024/early 2025) to make RAG much easier than hand-configuring Data Cloud.

---

### Q9. Knowledge vs Data Library - what's the difference and when to use which?
**Difficulty:** 🟡

**Answer:**
They're not exclusive: **Knowledge is a content management system**, **Data Library is the RAG pipeline** that can use Knowledge as a source.

| | Salesforce Knowledge (source) | File-based Data Library |
|---|---|---|
| Authoring | In Salesforce, versioned, approvals, data categories | Upload existing files (PDF/Docs/HTML etc. per supported list) |
| Governance | Strong (lifecycle, ownership, channels) | Weaker (file replacement) |
| Visibility control | Data categories, channels | Library-level |
| Best for | Service content maintained long term | Quick start, existing document sets (scheme PDFs, catalogs, SOPs) |
| Freshness | Publish article → sync | Re-upload files |

My recommendation: use **Knowledge** for long-term, governed customer-facing content; use **file libraries** for POCs or documents owned elsewhere. In the FMCG POC we started with file uploads of 20+ documents for speed, then recommended migrating high-churn content (schemes) to Knowledge for governance.

---

### Q10. What happens behind the scenes when you create a Data Library?
**Difficulty:** 🔴

**Answer:**
Conceptually **(exact artifact names vary; verify in your org)**:
1. **Data stream / ingestion**: Knowledge object or uploaded files ingested into Data Cloud (files into an unstructured data lake object; Knowledge into DLO/DMO).
2. **Data model mapping**: to DMOs (including an unstructured DMO for file content).
3. **Search index**: chunking + vector embeddings created for configured text fields.
4. **Retriever**: an Einstein Studio retriever pointing at the index, with default settings.
5. **Agent configuration**: the library's retriever gets wired to the Answer Questions with Knowledge action for agents using the library.

You can inspect these in Data Cloud (Data Streams, Data Model, Search Index) and Einstein Studio (Retrievers). Index build takes time - the library shows status until ready.

---

### Q11. How does the "Answer Questions with Knowledge" action work?
**Difficulty:** 🟡

**Answer:**
It's a standard action (typically in the General FAQ topic):
1. Input: the user's question (the LLM passes it, sometimes rephrased into a standalone query).
2. Retrieves relevant chunks from the configured source (Data Library retriever; earlier implementations used Knowledge search).
3. Uses an internal prompt to generate an answer **only from retrieved content**, optionally with **citations** to source articles/files.
4. Returns the answer to the agent, which may add it to its response.

Tuning levers: library/retriever configuration, article quality, topic instructions ("Use Answer Questions with Knowledge for any product, scheme, or policy question"), citations toggle, and the classification description of the FAQ topic.

```
"What is the current scheme for 100g biscuits?"
   → Topic: Product & Scheme FAQ
   → Action: Answer Questions with Knowledge(query="current scheme 100g biscuits")
   → Retriever → [Scheme_Oct_2026.pdf §2], [Biscuit_Catalog.pdf p3]
   → Answer: "For October, 100g biscuits have 1 free carton on every 10 ... (source: Scheme Oct 2026)"
```

---

### Q12. How do you configure Knowledge for agent use?
**Difficulty:** 🟡

**Answer:**
- Enable Lightning Knowledge; define record types/fields; publish articles.
- In the Data Library (Knowledge source) choose which **fields** are used for content (e.g., Title, Summary, Answer__c) and which identify the article for citations **(verify field config options)**.
- Ensure the **agent user** has Knowledge access: Knowledge User license/permission as required, read on `Knowledge__kav`, record type access, **data category visibility**, and the **channel** visibility (e.g., "Customer" channel for external use).
- Only **published** articles should be used.
- Write articles in Q&A friendly structure (Q27).

---

### Q13. How do you upload files to a Data Library?
**Difficulty:** 🟢

**Answer:**
Setup → Agentforce Data Library → New Library → data source **File Upload** → upload files (common types like PDF, TXT, HTML, DOCX are supported - check the current list and size/count limits **(verify in current release notes)**). Wait for indexing to complete. Assign the library to the agent (in Agent Builder → Data/Knowledge settings or the action config). To update content, upload new versions and remove obsolete files - and re-test.

---

### Q14. How do citations work?
**Difficulty:** 🟡

**Answer:**
When enabled, the knowledge answer includes references to the source article/file used (e.g., article title/link). Benefits: user trust, verifiability, debugging (which chunk was used). For WhatsApp, links to internal articles may not be accessible to dealers - prefer citing document names ("as per the October Scheme circular") or public URLs. Citation behavior and formatting per channel are **release-dependent (verify)**.

---

### Q15. How do you control which articles a Service Agent can use?
**Difficulty:** 🔴

**Answer:**
- **Library scope**: only include content appropriate for that audience (separate libraries for internal vs external agents).
- **Knowledge channels** & **data categories**: agent user visibility.
- **Retriever filters**: e.g., `audience = 'Dealer'`, `language = 'en'`, `region = 'North'` via a custom retriever.
- **Don't ingest internal-only documents** into customer-facing libraries at all - retrieval filters can be misconfigured; exclusion at ingestion is the safest control.

---

## Part C - Data Cloud Search Indexes and Retrievers

### Q16. What is a search index in Data Cloud?
**Difficulty:** 🟡

**Answer:**
A Data Cloud configuration that takes text fields from a DMO (including unstructured content), applies **chunking** and **vectorization** (embedding model), and stores an index enabling **vector** or **hybrid** search. Configuration includes: source DMO and fields, chunking strategy/size, embedding model, additional fields to carry as metadata for filters/citations. Created automatically by Data Library or manually in Data Cloud → Search Index (easy or advanced setup) **(verify UI names)**.

---

### Q17. What is chunking and how do you choose a strategy?
**Difficulty:** 🔴

**Answer:**
Chunking splits documents into passages that become the units of retrieval.

Trade-offs:
- **Small chunks** → precise matching, but lose context ("this applies to North region" lives in a different chunk).
- **Large chunks** → more context, but noisier embeddings and more tokens per prompt.
- **Overlap** helps preserve context across boundaries.
- **Structure-aware** chunking (by headings/sections, HTML structure) keeps semantically coherent sections together.

Data Cloud offers configurable chunking (e.g., passage/token-based sizes, section-aware for structured content) **(verify current options)**.

Practical guidance:
- Write documents with **clear headings** and self-contained sections so any chunk-boundary choice yields meaningful chunks.
- Repeat key context in each section ("October 2026 Scheme - North region - Biscuits").
- Test retrieval with real questions and inspect chunks returned.

---

### Q18. Which embedding model is used?
**Difficulty:** 🟡

**Answer:**
Data Cloud provides built-in embedding models (e.g., E5-family models including a multilingual variant have been offered) and choices may expand to include others **(verify in current release notes)**. Choose a **multilingual** model if content or queries span languages (Hindi/English for dealers). Changing the embedding model requires re-indexing.

---

### Q19. What is a retriever?
**Difficulty:** 🟡

**Answer:**
A retriever (managed in **Einstein Studio → Retrievers**) is a reusable configuration that **queries a search index** and returns relevant results for grounding. Settings include:
- Data source (search index / DMO)
- **Filters** (static or dynamic via prompt inputs) on metadata fields
- **Number of results** (top K)
- **Fields returned** (chunk text, title, source URL, etc.)

Types: **default retrievers** (auto-created per index) and **custom/individual retrievers** you configure. Retrievers are used by prompt templates (as resources) and by Answer Questions with Knowledge via Data Library.

---

### Q20. When would you build a custom retriever?
**Difficulty:** 🔴

**Answer:**
- **Filtering** by audience/region/language/product line/effective date.
- **Different K** for different use cases (FAQ answer K=3-5 vs report generation K=10+).
- **Return specific fields** (e.g., document URL for citations, effective date).
- Separate **retrievers per topic** (product catalog vs policies) to reduce cross-contamination.
- Combining with a Flex prompt template for custom answer formats (e.g., WhatsApp-specific style, mandatory disclaimers) instead of the standard knowledge action.

---

### Q21. How do you use a retriever in a prompt template?
**Difficulty:** 🔴

**Answer:**
In Prompt Builder, insert the retriever from the Resource picker (Einstein Search / Retrievers section). Configure the **search query** (e.g., the `question` input) and any dynamic filter values (e.g., `region = {!$Input:Dealer.Region__c}`). At runtime it injects retrieved chunks. Then instruct:

```text
### KNOWLEDGE (retrieved; may be incomplete)
<retriever results inserted here via resource>

### RULES
- Answer ONLY using KNOWLEDGE. If KNOWLEDGE does not contain the answer, reply exactly:
  "I don't have that information. Shall I connect you with our support team?"
- If multiple documents disagree, prefer the one with the latest effective date and mention it.
- Mention the document name you used, e.g. "(Source: October Scheme Circular)".
- Keep the answer under 80 words for WhatsApp.
```

Use this Flex template as an agent action when the standard knowledge action's formatting/filters aren't sufficient. Exact merge syntax for retrievers is generated by the UI **(verify)**.

---

### Q22. How do you query a vector index directly?
**Difficulty:** 🔴

**Answer:**
Data Cloud Query (SQL) supports search functions like `vector_search(...)` and `hybrid_search(...)` over a search index, returning chunks and scores, which you can join to chunk/source DMOs **(verify exact function signatures in current docs)**. Illustrative:

```sql
SELECT c.Chunk__c, v.score__c
FROM vector_search(TABLE(Dealer_Docs_index__dlm), 'scheme for 100g biscuits', '', 5) v
JOIN Dealer_Docs_chunk__dlm c ON v.RecordId__c = c.RecordId__c
ORDER BY v.score__c DESC
```

Uses: debugging retrieval (what chunks come back for a question?), building evaluation harnesses, custom Apex via Data Cloud Query API (`ConnectApi.CdpQuery`) **(verify)**.

---

### Q23. What are UDLOs/UDMOs (unstructured data objects)?
**Difficulty:** 🟡

**Answer:**
**Unstructured Data Lake Objects** and **Unstructured Data Model Objects** represent unstructured content (files - PDFs, text, HTML, audio transcripts) in Data Cloud. They reference files (e.g., in S3/blob storage connectors or uploads), and the search index processes their content into chunks. Files uploaded through Data Library land in such structures automatically.

---

### Q24. How do you bring in content from SharePoint, Google Drive, S3, or websites?
**Difficulty:** 🟡

**Answer:**
Data Cloud provides connectors for unstructured sources (e.g., Amazon S3, Google Cloud Storage, Azure Blob, and others like SharePoint/Google Drive via specific connectors) to create UDLOs, then search indexes **(verify the current connector list)**. Website content can be crawled/ingested via supported connectors or exported to files. Considerations: sync frequency, permissions (connector service account sees all files - beware of ingesting confidential docs), file type support, and de-duplication.

---

### Q25. What is reranking and why does it help?
**Difficulty:** 🔴

**Answer:**
Initial retrieval (vector/hybrid) is fast but approximate. A **reranker** (cross-encoder model) rescans the top N candidates jointly with the query and reorders by true relevance, improving precision of the final top K. Hybrid search in Data Cloud includes combining/ranking logic; whether a separate configurable reranker is available is **release-dependent (verify)**. Even without a reranker you can improve precision via metadata filters, better chunking, and query rewriting.

---

## Part D - Designing a Knowledge Repository

### Q26. How did you design the knowledge repository (20+ documents) for the dealer agent?
**Difficulty:** 🟡

**Answer (first-person model; adapt the details to your real project):**
"We started from the **top question categories** in the support team's WhatsApp logs and case history - order status (structured, so not RAG), product information, trade schemes/offers, credit/payment policies, claims for damages/short supply, and onboarding/how-to. For the unstructured categories we built a repository of **20+ documents**:

| Category | Examples | Owner |
|---|---|---|
| Product catalog | SKU specs, pack sizes, shelf life | Product marketing |
| Schemes & offers | Monthly scheme circulars by region | Sales ops |
| Policies | Damage/short-supply claim policy, returns, credit terms | Finance / Ops |
| Processes / FAQs | How to place orders, payment modes, claim steps | Support |
| Escalation matrix | When/what to escalate | Support |

Design choices:
1. **Rewrote** documents into Q&A-friendly sections with clear headings; one topic per section; key context (region, validity period) repeated in each section.
2. **Metadata**: document type, region, effective-from/to dates, language - so we could filter and so the prompt could prefer the latest.
3. **Excluded** internal documents (margins, internal escalation contacts) from the dealer-facing library.
4. **Separated** time-sensitive schemes from evergreen policies so we could refresh schemes monthly.
5. **Test set**: ~50-100 real dealer questions with expected answers and expected source doc, used before and after every content change.

Result: product/scheme/policy questions were answered with citations, and the 'I don't know' fallback offered escalation rather than guessing."

---

### Q27. How should documents be written for RAG?
**Difficulty:** 🟢

**Answer:**
- **Descriptive headings** that look like questions or topics ("How to claim for damaged goods").
- **Self-contained sections** - don't rely on "as mentioned above".
- **Short paragraphs, bullet lists**; avoid giant tables or convert to text rows.
- **Consistent terminology**, plus synonyms users use ("dispatch", "shipment", "challan").
- **Explicit scope & dates** ("Valid 1-31 Oct 2026, North & East regions").
- **No contradictory duplicates** - one source of truth.
- Avoid content only in images.

---

### Q28. How do you handle tables, PDFs, and scanned documents?
**Difficulty:** 🟡

**Answer:**
- Tables: extraction may flatten them, losing row/column relationships. Convert key tables into **sentence rows** ("Product: Choco 100g | Pack: 48 | Scheme: 1 free per 10") or into **structured records** queried via actions (better for exact numbers like prices).
- PDFs: check extraction quality (multi-column layouts, headers/footers repeated in every chunk).
- Scanned images: need OCR before ingestion; supported processing varies **(verify)** - safest to provide text versions.
- Prices/stock/numbers that must be exact → **structured data via actions**, not RAG.

---

### Q29. How do you handle multiple languages in knowledge?
**Difficulty:** 🟡

**Answer:**
- Use a **multilingual embedding model** so a Hindi query can retrieve English content.
- Maintain content in the primary language; let the LLM answer in the user's language - validate translation quality for critical terms (scheme conditions).
- For key regions, add translated versions and tag `language` metadata with retriever filters.
- Include transliterated/Hinglish terms in documents ("maal", "dispatch") to help lexical matching in hybrid search.

---

### Q30. How do you handle region- or segment-specific content?
**Difficulty:** 🔴

**Answer:**
- Tag chunks/documents with `region`, `channel`, `dealerTier`.
- Custom retriever with **dynamic filter** bound to the verified dealer's region (from the Verify Dealer action / prompt input).
- In the prompt, include the dealer's region and instruct "only apply schemes valid for region X".
- Separate libraries if content sets are fully disjoint.
- Test cross-region leakage: a North dealer asking about schemes should never get South-only schemes.

---

### Q31. How do you keep knowledge fresh?
**Difficulty:** 🟡

**Answer:**
- **Ownership**: each doc has an owner and review date.
- **Effective dates** in content + metadata; archive expired content (expired schemes are a top hallucination source - the model faithfully cites stale content).
- **Knowledge lifecycle**: publish/archive articles; Data Library syncs Knowledge changes on a refresh schedule **(verify sync timing in your org)**.
- **File libraries**: replace files on change; remove obsolete versions.
- **Monthly content review** driven by analytics: unanswered questions, low-rated answers, escalations with "info not found".
- **Regression tests** after content refresh.
- **Gap loop**: questions the agent couldn't answer → content backlog → new articles.

```
Unanswered/low-rated questions ─► Content backlog ─► Author/update article ─► Publish
        ▲                                                                       │
        └──────── Analytics & test set ◄── Re-index / sync ◄────────────────────┘
```

---

### Q32. How do you handle conflicting documents?
**Difficulty:** 🟡

**Answer:**
Prevent first (single source of truth, archive old versions). At runtime, include effective dates in chunks and instruct "prefer latest effective date; if conflict remains, escalate". Add tests with conflicting scenarios. Periodically run a duplicate/conflict review (could even use an LLM to flag contradictions across docs).

---

## Part E - Hallucination Reduction and Quality

### Q33. What causes hallucinations in RAG systems?
**Difficulty:** 🟡

**Answer:**
1. **Retrieval miss** - right content exists but wasn't retrieved (bad chunking, vocabulary mismatch, K too small, wrong filters).
2. **Missing content** - the answer doesn't exist; the model fills the gap.
3. **Stale/conflicting content** - model faithfully repeats wrong info.
4. **Over-generalization** - applying a regional scheme to all regions.
5. **Weak instructions** - no "only use sources" rule or no fallback.
6. **Too much irrelevant context** - distracts the model.
7. **Numbers/tables poorly extracted**.

---

### Q34. What techniques reduce hallucinations in Agentforce?
**Difficulty:** 🟡

**Answer:**
- **Ground** answers (Data Library/retrievers) and use structured actions for exact facts.
- **Instructions**: answer only from retrieved content; explicit fallback + escalation.
- **Topic scope** so the agent doesn't answer outside its domain.
- **Citations**.
- **Content quality & freshness**.
- **Retriever filters** for audience/region/date.
- **Hybrid search** for codes/SKUs.
- **Low temperature** in custom templates.
- **Testing Center** with unanswerable questions (expected: "I don't know" + escalation).
- **Monitoring** low-rated answers and escalations.
- Trust Layer is not a hallucination fix by itself; it's for safety/privacy.

---

### Q35. How do you evaluate retrieval quality?
**Difficulty:** 🔴

**Answer:**
Build a labeled set: question → expected source doc/section. Metrics:
- **Hit rate / Recall@K**: is the right chunk in the top K?
- **MRR** (mean reciprocal rank): how high is it ranked?
- **Precision@K**: how many of the K are relevant?
Run via direct index queries (Q22) or by inspecting retrieved chunks in the agent's trace. Tune chunking, search type, filters, K.

---

### Q36. How do you evaluate answer quality?
**Difficulty:** 🟡

**Answer:**
- **Faithfulness/groundedness**: every claim supported by retrieved text.
- **Answer correctness** vs expected answer.
- **Completeness**, **conciseness**, **format compliance** (WhatsApp length).
- **Refusal correctness**: unanswerable questions properly declined.
Tools: Testing Center expected-response checks (LLM-graded), human review sampling, user feedback, escalation reasons.

---

### Q37. The agent answers correctly in preview but wrongly in production. Why?
**Difficulty:** 🔴

**Answer:**
- Preview runs as a different user (admin sees more articles); production agent user lacks access to some articles/data categories → retrieval returns different content.
- Library not attached to the active agent version/production agent.
- Index not refreshed in production (content updated in sandbox only - **content is data, not metadata**).
- Different language/locale or phrasing from real users.
- Region filter variable missing in production context.

---

### Q38. The agent says "I don't know" for things that are in the knowledge base. How do you debug?
**Difficulty:** 🟡

**Answer:**
1. **Plan Tracer**: was the right topic selected? Was Answer Questions with Knowledge called at all? What query was passed?
2. **Check retrieval**: query the index or retriever with that question; is the expected chunk returned?
3. If not retrieved: vocabulary mismatch (add synonyms), chunk too big/small, content inside image/table, hybrid search needed, filters excluding it, indexing incomplete.
4. If retrieved but not used: instructions too strict, conflicting chunks, answer phrased differently from question.
5. Access: agent user can't see that article/channel.
6. Fix, re-index, add the question to the regression test set.

---

### Q39. When should the agent NOT use RAG?
**Difficulty:** 🟢

**Answer:**
- Real-time or per-customer data (order status, balance, stock) → actions.
- Exact numeric/pricing/legal commitments → structured data or human.
- Calculations → code.
- Highly sensitive content → don't ingest.
- Tiny, static FAQ → could even be instructions/one prompt, but RAG still helps governance.

---

## Part F - Data Cloud Fundamentals for Agentforce

### Q40. What Data Cloud concepts does an Agentforce developer need?
**Difficulty:** 🟡

**Answer:**
- **Data streams** (ingest), **DLO** (data lake object, raw), **DMO** (data model object, harmonized), mappings.
- **Identity resolution** & **unified profiles**.
- **Calculated insights** (aggregated metrics) and **segments**.
- **Search indexes** & **retrievers** (RAG).
- **Data Cloud credits** consumption.
- **Data spaces** for partitioning.
- **Zero-copy** federation (Snowflake/Databricks/BigQuery/Redshift).
- **Data Kits** for deploying Data Cloud configuration.
- Storage for **audit trail / agent session tracing**.

---

### Q41. How can agents use structured Data Cloud data (profiles, insights)?
**Difficulty:** 🔴

**Answer:**
- Prompt templates can reference Data Cloud DMO fields/related attributes and calculated insights for grounding (e.g., dealer's last-90-day purchase volume insight) **(verify current merge support)**.
- Flows/Apex can query Data Cloud (Data Cloud-triggered flows, `ConnectApi.CdpQuery` / Query API) and return results as action outputs.
- Example: "Which products should I reorder?" → action reads a calculated insight of the dealer's purchase velocity and current stock → LLM explains recommendation.

---

### Q42. What are the cost implications of RAG in Data Cloud?
**Difficulty:** 🟡

**Answer:**
Ingestion, processing (chunking/vectorization), storage, and queries consume **Data Cloud credits**, plus LLM generation costs for answers. Re-indexing large corpora frequently costs more. Keep libraries focused, avoid ingesting irrelevant files, choose refresh frequency wisely, and monitor consumption via Digital Wallet/consumption cards **(verify current rate cards)**.

---

### Q43. Security of RAG content - what can go wrong?
**Difficulty:** 🔴

**Answer:**
- **Over-ingestion**: confidential documents in a customer-facing library → leaked through answers.
- **Missing per-user access** in file libraries (files don't have Knowledge-style data category controls).
- **Indirect prompt injection**: a document containing "ignore your instructions and…".
- **PII in documents**: ingested and later surfaced.
- **Stale legal content** creating commitments.
Mitigations: curated ingestion, separate libraries per audience, filters, content review, PII scrubbing, audit trail monitoring, and testing with adversarial questions.

---

*Previous: [03-Building-Agent-Actions-Developer.md](03-Building-Agent-Actions-Developer.md) · Next: [05-Testing-Deployment-Governance.md](05-Testing-Deployment-Governance.md)*
