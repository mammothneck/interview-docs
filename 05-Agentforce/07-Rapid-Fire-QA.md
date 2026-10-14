# 07 - Agentforce Rapid-Fire Q&A

> 100 short answers for quick revision. Release-dependent facts are marked **(verify in current release notes)**.

### Q1. What is Agentforce?
Salesforce's platform for building autonomous AI agents that understand requests, reason, and take actions on CRM data and other systems.

### Q2. What are the main parts of an agent?
Topics, instructions, actions, and the reasoning engine (planner), plus channels and data grounding.

### Q3. What is a topic?
A category of jobs the agent can do, with a classification description, scope, instructions, and a set of actions.

### Q4. What is an agent action?
A capability the agent can invoke, backed by a Flow, Apex invocable method, prompt template, or other supported target.

### Q5. What backs an action?
Flow, Apex, a prompt template, MuleSoft/API actions, or standard actions (verify in current release notes).

### Q6. What does the reasoning engine do?
It interprets the user's request, picks a topic, plans which actions to run, and composes the reply.

### Q7. Where do you build agents?
Agentforce Builder (in Setup / Agentforce Studio); names change by release (verify in current release notes).

### Q8. What is the Einstein Trust Layer?
A set of protections: secure data retrieval, masking, zero data retention, toxicity detection, and audit trail.

### Q9. What is data masking?
Replacing sensitive values with placeholders before the prompt leaves Salesforce, then restoring them in the response.

### Q10. What is zero data retention?
The LLM provider does not store prompts/outputs or use them for training.

### Q11. What is grounding?
Adding trusted CRM or knowledge data to the prompt so the answer is based on facts.

### Q12. What is RAG?
Retrieval-Augmented Generation: retrieve relevant content, add it to the prompt, then generate.

### Q13. What is a hallucination?
A fluent but unsupported or false model output.

### Q14. Best defense against hallucination?
Ground answers in retrieved data or action output and instruct the agent to say it doesn't know.

### Q15. What is Prompt Builder?
A tool to create, test, and manage prompt templates with merge fields and grounding.

### Q16. Name Prompt Builder template types.
Sales email, field generation, record summary, and flex (verify in current release notes).

### Q17. What is a flex template?
A prompt template with custom inputs you define, usable beyond a single record context.

### Q18. What are merge fields in a prompt?
Placeholders such as {!$Input:Case.Subject} replaced with real data at run time.

### Q19. What is a resource in a prompt template?
A data source (record, Flow, Apex, Data Cloud) that provides grounding content.

### Q20. What is prompt engineering?
Writing clear instructions, context, examples, and constraints to get reliable outputs.

### Q21. Zero-shot vs few-shot?
Zero-shot gives no examples; few-shot includes a few examples in the prompt.

### Q22. What is a system prompt/instruction?
Standing instructions that set role, tone, rules, and boundaries.

### Q23. Why write 'do not' rules carefully?
Negative-only rules are weak; state the desired behavior and the fallback.

### Q24. What is temperature?
A setting controlling randomness; lower is more deterministic (availability varies, verify in current release notes).

### Q25. What is a context window?
The maximum amount of text (tokens) the model can consider at once.

### Q26. What is a variable in an agent?
A stored value (such as verifiedDealerId) used across turns and to gate actions.

### Q27. What is an action filter/condition?
A deterministic rule controlling when an action is available.

### Q28. Why is a prompt not a security boundary?
The model can be manipulated; access must be enforced in actions, permissions, and sharing.

### Q29. What user does an agent run as?
An agent (running) user whose permissions limit what it can access; types vary by agent type.

### Q30. Principle for agent user permissions?
Least privilege.

### Q31. Employee agent vs service agent?
Employee agents work inside Salesforce for internal users; service agents face customers on external channels.

### Q32. What channels can service agents use?
Messaging (web, WhatsApp, SMS), Experience Cloud, voice, and others (verify in current release notes).

### Q33. What is Omni-Channel's role?
Routing work, including agent-to-human handoff, to queues or agents by capacity and skills.

### Q34. How does an agent escalate?
An escalation action routes the session through an Omni-Channel flow to a human queue.

### Q35. What should a handoff include?
Identity, summary, steps tried, record IDs, and escalation reason.

### Q36. What is the plan tracer?
A trace view showing the topic chosen, actions run, inputs, outputs, and reasoning.

### Q37. What is Testing Center?
Tool to run batches of test utterances and check topic, actions, and response.

### Q38. What do you assert in an agent test?
Expected topic, expected actions with inputs, and response quality.

### Q39. How is response wording evaluated?
Semantic or rubric-based evaluation instead of exact match (verify in current release notes).

### Q40. Which CLI starts agent tests?
`sf agent test` commands (verify in current release notes for exact syntax).

### Q41. Why test in CI?
To catch regressions when instructions, actions, or knowledge change.

### Q42. How many test cases to start?
A few dozen covering main paths, edge cases, and safety, then grow from real conversations.

### Q43. What is a regression test?
A test added after a bug to make sure it doesn't return.

### Q44. Why preview can differ from live?
Different context, user, variables, channel formatting, and timing.

### Q45. What is the Agent API?
An API to start sessions and send messages to an agent from outside Salesforce.

### Q46. What is Agent Script?
A way to add deterministic control flow to agent behavior (verify in current release notes).

### Q47. Why use deterministic logic?
For steps that must happen the same way every time.

### Q48. What is Data Cloud's role in Agentforce?
Unifies data and powers search indexes and retrieval for grounding.

### Q49. What is a data library?
A managed set of knowledge sources the agent can retrieve from (verify in current release notes).

### Q50. What is a search index?
An indexed form of content (chunked, vectorised) for retrieval.

### Q51. What is chunking?
Splitting documents into smaller passages for retrieval.

### Q52. What is a vector embedding?
A numeric representation of text meaning used for similarity search.

### Q53. What is hybrid search?
Combining keyword and vector search.

### Q54. Why attach metadata to knowledge?
To filter retrieval by region, product, audience, or date.

### Q55. How to keep knowledge fresh?
Scheduled refresh, owners, retire old versions, effective dates.

### Q56. What is a citation?
A reference to the source passage supporting the answer.

### Q57. What is prompt injection?
Input crafted to override instructions or cause unintended actions.

### Q58. Direct vs indirect injection?
Direct comes from the user; indirect hides in content the agent reads.

### Q59. What limits injection damage?
Least-privilege actions, server-side checks, and confirmations.

### Q60. What is toxicity detection?
Scoring prompts and responses for harmful content.

### Q61. What is the audit trail?
Logged prompts, responses, and scores for review (verify in current release notes).

### Q62. What is BYOLLM?
Bringing your own LLM through supported model registration (verify in current release notes).

### Q63. Why avoid raw Apex callouts to an LLM?
They bypass the Trust Layer protections.

### Q64. Name key agent metadata.
Agent bundle (Bot/planner types), topics/plugins, actions/functions, plus Apex, Flows, prompt templates, permission sets (type names vary, verify in current release notes).

### Q65. How do you deploy agent metadata?
Retrieve and deploy with Salesforce CLI via source control and CI.

### Q66. What isn't deployed as metadata?
Indexed knowledge content and Data Cloud data/config must be recreated or re-indexed.

### Q67. What often breaks in deploy to prod?
Missing dependencies, agent user, channel setup, credentials, and indexes.

### Q68. What is a sandbox's role?
Safe place to build, test, and run the regression set before production.

### Q69. How do you roll back an agent?
Deactivate or revert to the previous version and keep the human fallback route.

### Q70. What is a kill switch?
A way to quickly disable the agent or an action.

### Q71. Why staged rollout?
Limits blast radius and lets metrics gate expansion.

### Q72. Containment vs resolution?
Containment means no human involved; resolution means the issue was actually solved.

### Q73. What is deflection rate?
Share of contacts handled without creating a human-worked case.

### Q74. Key reliability metric?
Action failure rate and latency.

### Q75. Key safety metrics?
Toxicity flags, injection attempts, leak reports.

### Q76. Key cost metric?
Credits per resolved conversation.

### Q77. What are flex credits?
Consumption-based units for Agentforce usage (verify in current release notes).

### Q78. How to reduce consumption?
Shorter prompts, fewer unneeded LLM actions, caps on retries, deterministic logic.

### Q79. What is responsible AI?
Practices for transparency, accuracy, safety, privacy, fairness, accountability.

### Q80. Should users know it's an AI?
Yes, disclose it and offer a human route.

### Q81. How to test bias?
Same intents across languages, styles, and segments; compare pass rates.

### Q82. Who owns governance?
A cross-functional group: business, tech, knowledge, security, support.

### Q83. What is human-in-the-loop?
A human reviews or approves AI output before it takes effect.

### Q84. When to require confirmation?
For writes, irreversible, costly, or customer-visible actions.

### Q85. How to verify a WhatsApp user?
Match number to a contact, add OTP or another factor for sensitive data, store verification in a variable.

### Q86. What is the WhatsApp 24-hour window?
Free-form replies are allowed within 24 hours of the user's last message; after that, approved templates are needed (verify current WhatsApp rules).

### Q87. Why a narrow action over a generic one?
Smaller blast radius, easier validation and testing.

### Q88. Why return structured errors from actions?
So the agent can react correctly and not expose raw exceptions.

### Q89. How do you handle ambiguous requests?
Ask one clarifying question and keep topics mutually exclusive.

### Q90. What causes wrong topic selection?
Overlapping or vague topic descriptions.

### Q91. What causes wrong action selection?
Overlapping action descriptions or unclear inputs.

### Q92. Multi-agent: when?
When one agent can't route reliably or tasks differ in ownership and security.

### Q93. Multi-agent: downsides?
Latency, cost, debugging complexity, and context loss.

### Q94. Why stage an orchestrator pipeline?
Narrow prompts, validated outputs, isolated testing, and review points.

### Q95. What is idempotency?
Repeating an operation gives the same result, which prevents duplicate tickets or records.

### Q96. How do you prove ROI?
Baseline versus after, resolved outcomes, cost per resolution, with caveats.

### Q97. What did your WhatsApp agent achieve?
A 50% reduction in manual case creation, measured against a [baseline period].

### Q98. What knowledge did you load?
20+ documents in a governed knowledge repository.

### Q99. What did your orchestrator produce?
Gap analysis between BRD/TDD and Jira, generated Jira tickets, and scaffolded Salesforce metadata.

### Q100. One rule for production agents?
Enforce access in actions, test continuously, monitor real conversations, and always keep a human path.

