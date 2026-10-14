# 02 - Asynchronous JavaScript (for LWC Interviews)

> Almost every LWC talks to the server: `@wire`, imperative Apex, LDS, `fetch` to external APIs (via CSP Trusted Sites), timers for debounce. A 3+ year candidate is expected to explain the **event loop**, write **Promise/async** code with proper error handling, and implement **debounce/throttle** from memory.

Difficulty tags: **[Basic]**, **[Intermediate]**, **[Advanced]**.

---

## Table of Contents

**A. The Event Loop**
- Q1. Is JavaScript single-threaded? How does it do async work?
- Q2. Explain the event loop
- Q3. Call stack, Web APIs, task queue, microtask queue
- Q4. Microtasks vs macrotasks - examples of each
- Q5. When does the browser render relative to the event loop?
- Q6. What is `queueMicrotask`?
- Q7. Can microtasks starve the event loop?
- Q8. Does `setTimeout(fn, 0)` run immediately?

**B. Callbacks**
- Q9. What is a callback? Sync vs async callbacks
- Q10. What is callback hell and how do you fix it?
- Q11. Inversion of control problem

**C. Promises**
- Q12. What is a Promise? States?
- Q13. Creating a Promise; the executor runs synchronously
- Q14. `.then`, `.catch`, `.finally` - what do they return?
- Q15. Promise chaining - returning values vs returning promises
- Q16. `Promise.all`
- Q17. `Promise.allSettled`
- Q18. `Promise.race`
- Q19. `Promise.any`
- Q20. Comparison table of the combinators
- Q21. `Promise.resolve` / `Promise.reject`
- Q22. Promisify a callback API
- Q23. `Promise.withResolvers`
- Q24. Unhandled promise rejections

**D. async / await**
- Q25. What do async functions return?
- Q26. How does `await` work under the hood?
- Q27. Sequential vs parallel awaits
- Q28. `await` inside loops (`forEach` vs `for...of`)
- Q29. Error handling with try/catch/finally
- Q30. Top-level await
- Q31. async/await vs `.then()` - which to choose?

**E. Error Handling Patterns**
- Q32. Why does a try/catch not catch an error in a setTimeout?
- Q33. Retry with exponential backoff
- Q34. Timeout a promise
- Q35. Cancelling async work (AbortController)

**F. Timers, Debounce, Throttle**
- Q36. setTimeout vs setInterval; clearing them
- Q37. Implement debounce
- Q38. Implement throttle
- Q39. Debounce vs throttle - when to use which
- Q40. Debounced search in LWC

**G. fetch**
- Q41. How does `fetch` work? Does it reject on 404?
- Q42. POST with fetch, headers, JSON
- Q43. Can you call external APIs with fetch from LWC?

**H. Async in LWC**
- Q44. How do imperative Apex calls return promises?
- Q45. @wire vs imperative Apex
- Q46. Handling loading state and errors for Apex calls
- Q47. Calling multiple Apex methods in parallel
- Q48. Refreshing data: refreshApex / notifyRecordUpdateAvailable / RefreshEvent
- Q49. Async lifecycle hooks - can connectedCallback be async?
- Q50. Race conditions in LWC (stale responses)

**I. Predict the Output (Event Loop Puzzles)**
- P1 to P15

---

## A. The Event Loop

### Q1. Is JavaScript single-threaded? How does it do async work? — [Basic]

JavaScript **execution** is single-threaded: one call stack, one thing at a time per agent (tab/worker). Async work is possible because the **host environment** (browser or Node) provides APIs — timers, network (`fetch`/XHR), DOM events — that run outside the JS thread. When they finish, they queue callbacks, and the **event loop** feeds them back to the JS thread when the call stack is empty.

Web Workers give true parallelism, but each worker has its own separate event loop and memory (communication via `postMessage`).

---

### Q2. Explain the event loop. — [Intermediate]

Simplified browser algorithm:

1. Run the current script / task to completion (call stack empties).
2. **Drain the microtask queue** completely (including microtasks queued by microtasks).
3. If it's time, **render** (requestAnimationFrame callbacks, style, layout, paint).
4. Pick the **next macrotask** (oldest task from a task queue) and go to step 1.

```
 ┌───────────── Call Stack ─────────────┐
 │ runs synchronous code                 │
 └──────────────────────────────────────┘
          │ empty?
          ▼
 ┌──── Microtask Queue (all of them) ────┐   Promise reactions, queueMicrotask,
 └──────────────────────────────────────┘   MutationObserver
          │ empty?
          ▼
     (maybe render: rAF, layout, paint)
          ▼
 ┌──── Macrotask/Task Queue (one) ───────┐   setTimeout, setInterval, I/O,
 └──────────────────────────────────────┘   UI events, MessageChannel
```

**One-liner for interviews:** "After every macrotask, the engine empties the entire microtask queue before taking the next macrotask or rendering."

---

### Q3. Describe the call stack, Web APIs, task queue, and microtask queue. — [Basic]

- **Call stack:** LIFO stack of execution contexts. Function call → push; return → pop. Overflow → `RangeError: Maximum call stack size exceeded`.
- **Web APIs:** Browser-provided features (timers, fetch, DOM). `setTimeout(cb, 1000)` hands `cb` to the timer API; JS continues.
- **Task (macrotask) queue:** Callbacks from timers, events, network completion wait here.
- **Microtask queue:** Higher-priority queue for promise callbacks, drained fully after each task.

---

### Q4. Microtasks vs macrotasks — examples? — [Intermediate]

| Microtasks | Macrotasks (tasks) |
|---|---|
| `Promise.then/catch/finally` callbacks | `setTimeout`, `setInterval` |
| Continuation after `await` | DOM event callbacks (user clicks) |
| `queueMicrotask(fn)` | `MessageChannel` / `postMessage` |
| `MutationObserver` callbacks | Network/I/O completion callbacks |
| | `setImmediate` (Node only) |

*`requestAnimationFrame` is neither — it runs in the rendering step.*
*In Node.js, `process.nextTick` runs before other microtasks.*

---

### Q5. When does the browser render relative to the event loop? — [Advanced]

Rendering happens **between macrotasks**, after the microtask queue is drained, typically ~60 times/sec (aligned with display refresh) and only if needed. Consequences:

- A long synchronous loop blocks rendering (frozen UI).
- An infinite chain of microtasks also blocks rendering.
- `setTimeout(fn, 0)` lets the browser potentially paint before `fn` runs.

**LWC connection:** LWC re-renders are batched: when you set several reactive fields in one handler, the engine schedules **one** re-render in a microtask, not one per assignment. That's why after `this.showModal = true;` the modal's DOM isn't available on the next line — query it in `renderedCallback` or after awaiting a tick (`await Promise.resolve()`), though `renderedCallback` is the idiomatic place.

---

### Q6. What is `queueMicrotask`? — [Intermediate]

Schedules a function in the microtask queue directly — equivalent to `Promise.resolve().then(fn)` but without creating a promise, and errors are reported (not converted to rejections).

```javascript
console.log('A');
queueMicrotask(() => console.log('C'));
console.log('B');
// A B C
```

---

### Q7. Can microtasks starve the event loop? — [Advanced]

Yes. Because the microtask queue is drained fully (including newly added microtasks) before moving on, a microtask that keeps scheduling microtasks will never let timers, events, or rendering run.

```javascript
function loop() { Promise.resolve().then(loop); }
loop(); // page freezes - no setTimeout callback or paint will ever happen
```

By contrast, a recursive `setTimeout` lets other work interleave.

---

### Q8. Does `setTimeout(fn, 0)` run immediately? — [Basic]

No. It runs **no sooner than** 0 ms, only after: the current synchronous code finishes, all microtasks drain, and any earlier tasks run. Browsers also clamp nested timers (nesting depth ≥ 5) to a **minimum ~4 ms**, and background tabs throttle timers heavily (often to ≥1s).

The delay is a *minimum*, not a guarantee.

---

## B. Callbacks

### Q9. What is a callback? Sync vs async callbacks? — [Basic]

A callback is a function passed to another function to be called later.

```javascript
[1, 2].map((x) => x * 2);         // synchronous callback - runs now
setTimeout(() => console.log('later'), 100); // asynchronous callback
```

Node-style error-first callback convention: `fn(err, result)`.

---

### Q10. What is callback hell? How do you fix it? — [Basic]

Deeply nested callbacks for sequential async steps ("pyramid of doom"), with duplicated error handling at each level.

```javascript
getUser(id, (err, user) => {
  if (err) return handle(err);
  getOrders(user, (err, orders) => {
    if (err) return handle(err);
    getInvoice(orders[0], (err, invoice) => {
      if (err) return handle(err);
      render(invoice);
    });
  });
});
```

**Fixes:** Promises (flat chains, single `.catch`), async/await (reads like synchronous code), named functions, modularization.

```javascript
try {
  const user = await getUser(id);
  const orders = await getOrders(user);
  render(await getInvoice(orders[0]));
} catch (e) { handle(e); }
```

---

### Q11. What is the "inversion of control" problem with callbacks? — [Advanced]

When you pass a callback to a third-party function, you trust it to call your callback exactly once, at the right time, with the right args. It might call it twice, never, synchronously sometimes and asynchronously other times ("Zalgo"), or swallow errors. Promises fix this: a promise settles **once**, `.then` callbacks are **always async** (microtask), and errors propagate.

---

## C. Promises

### Q12. What is a Promise? What are its states? — [Basic]

A Promise is an object representing the eventual result of an asynchronous operation.

States:
- **pending** — initial.
- **fulfilled** — completed with a value.
- **rejected** — failed with a reason.

Once fulfilled or rejected it's **settled** and immutable — it can't change state again. "Resolved" means its fate is locked in (it could be resolved to another pending promise, so "resolved" ≠ "fulfilled").

---

### Q13. How do you create a Promise? When does the executor run? — [Basic]

```javascript
const p = new Promise((resolve, reject) => {
  console.log('executor runs synchronously');
  setTimeout(() => resolve('done'), 100);
});
console.log('after constructor');
// "executor runs synchronously"
// "after constructor"
```

- The executor runs **synchronously** inside the constructor.
- Calling `resolve`/`reject` more than once has no effect after the first.
- A `throw` inside the executor rejects the promise.
- `resolve(value)` is sync, but the `.then` handlers run asynchronously as microtasks.

---

### Q14. What do `.then`, `.catch`, and `.finally` return? — [Intermediate]

Each returns a **new promise**.

- `.then(onFulfilled, onRejected)` — new promise resolves with the handler's return value (or rejects if it throws).
- `.catch(fn)` = `.then(undefined, fn)` — returns a promise that is **fulfilled** with the handler's return value (so the chain recovers) unless it throws again.
- `.finally(fn)` — runs regardless; receives no argument; **passes through** the original value/reason (unless `fn` throws or returns a rejected promise).

```javascript
Promise.reject(new Error('x'))
  .catch((e) => 'recovered')
  .then((v) => console.log(v)); // 'recovered'

Promise.resolve(1)
  .finally(() => 99)
  .then((v) => console.log(v)); // 1 (finally's return value ignored)
```

---

### Q15. Returning values vs returning promises in a chain — [Intermediate]

```javascript
fetchUser()
  .then((user) => fetchOrders(user.id))  // returns promise -> chain waits for it
  .then((orders) => orders.length)        // returns value -> next gets value
  .then((count) => console.log(count))
  .catch(console.error);
```

**Classic bug — forgetting to return:**
```javascript
fetchUser()
  .then((user) => { fetchOrders(user.id); }) // no return! next .then gets undefined immediately
  .then((orders) => console.log(orders));    // undefined
```

Also, an error from `fetchOrders` here would become an **unhandled rejection** because it isn't part of the chain.

---

### Q16. Explain `Promise.all`. — [Basic]

Takes an iterable of promises; returns a promise that:
- **fulfills** with an array of results **in input order** when **all** fulfill;
- **rejects immediately** with the first rejection reason (fail-fast). Other promises keep running; their results are ignored.

```javascript
const [accounts, contacts] = await Promise.all([getAccounts(), getContacts()]);
Promise.all([]); // resolves immediately with []
Promise.all([1, Promise.resolve(2)]); // non-promises are treated as resolved values -> [1, 2]
```

---

### Q17. Explain `Promise.allSettled`. — [Intermediate]

Waits for **all** to settle; never rejects. Result is an array of objects:

```javascript
const results = await Promise.allSettled([saveA(), saveB(), saveC()]);
// [{ status: 'fulfilled', value: ... }, { status: 'rejected', reason: ... }, ...]
const failures = results.filter((r) => r.status === 'rejected').map((r) => r.reason);
```

**Use when:** independent operations where partial success is acceptable (e.g., saving several child records and reporting which failed).

---

### Q18. Explain `Promise.race`. — [Intermediate]

Settles as soon as the **first** input settles — fulfilled *or* rejected.

```javascript
const timeout = (ms) => new Promise((_, rej) => setTimeout(() => rej(new Error('Timeout')), ms));
const data = await Promise.race([getData(), timeout(5000)]);
```

`Promise.race([])` stays pending forever.

---

### Q19. Explain `Promise.any`. — [Intermediate]

Fulfills with the **first fulfilled** value; ignores rejections unless **all** reject, in which case it rejects with an `AggregateError` (with `.errors` array).

```javascript
try {
  const fastest = await Promise.any([fetchMirror1(), fetchMirror2()]);
} catch (e) {
  console.log(e instanceof AggregateError, e.errors);
}
Promise.any([]); // rejects with AggregateError
```

---

### Q20. Compare the four combinators. — [Intermediate]

| Method | Resolves when | Rejects when | Empty input |
|---|---|---|---|
| `all` | All fulfill (array of values) | First rejection | Fulfills `[]` |
| `allSettled` | All settle (array of status objects) | Never | Fulfills `[]` |
| `race` | First settles (fulfilled) | First settles (rejected) | Pending forever |
| `any` | First fulfills | All reject (AggregateError) | Rejects |

---

### Q21. What do `Promise.resolve` and `Promise.reject` do? — [Basic]

```javascript
Promise.resolve(42);           // already-fulfilled promise
Promise.resolve(existingPromise) === existingPromise; // true for native promises
Promise.resolve(thenable);     // adopts the thenable's state
Promise.reject(new Error('x'));// already-rejected promise (reason not unwrapped)
```

Useful to normalize "maybe sync, maybe async" values.

---

### Q22. Promisify a callback-based function. — [Intermediate]

```javascript
function promisify(fn) {
  return function (...args) {
    return new Promise((resolve, reject) => {
      fn.call(this, ...args, (err, result) => {
        if (err) reject(err);
        else resolve(result);
      });
    });
  };
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
await sleep(500);
```

---

### Q23. What is `Promise.withResolvers()`? — [Advanced]

ES2024 static method returning `{ promise, resolve, reject }` so you can resolve a promise from outside its executor without the "deferred" boilerplate.

```javascript
const { promise, resolve, reject } = Promise.withResolvers();
button.addEventListener('click', resolve, { once: true });
await promise;
```

Old pattern:
```javascript
let resolve, reject;
const promise = new Promise((res, rej) => { resolve = res; reject = rej; });
```

---

### Q24. What is an unhandled promise rejection? — [Intermediate]

A promise rejects and no rejection handler is attached by the time the microtask queue drains. Browsers fire `unhandledrejection` on `window` and log an error; Node (v15+) crashes the process by default.

```javascript
window.addEventListener('unhandledrejection', (e) => console.error(e.reason));
```

**LWC connection:** An imperative Apex call without `.catch` / try-catch leaves errors unhandled — the user sees nothing (or a generic error), and you lose the chance to show a toast. Always handle errors.

---

## D. async / await

### Q25. What does an async function return? — [Basic]

Always a **Promise**:
- `return value` → promise fulfilled with value.
- `throw err` → promise rejected with err.
- `return promise` → adopts that promise's state.

```javascript
async function f() { return 1; }
f();                 // Promise {<fulfilled>: 1}
f().then(console.log); // 1
```

---

### Q26. How does `await` work under the hood? — [Advanced]

`await x`:
1. Converts `x` to a promise (`Promise.resolve(x)`).
2. **Suspends** the async function, returning control to the caller (the code before the first `await` ran synchronously).
3. When the promise settles, the rest of the function is scheduled as a **microtask**: it resumes with the value, or throws the rejection reason at the `await` point.

Conceptually async/await = generators + promises. Even `await` on a non-promise (`await 5`) yields to the microtask queue.

```javascript
async function a() {
  console.log(1);
  await null;
  console.log(3);
}
a();
console.log(2);
// 1 2 3
```

---

### Q27. Sequential vs parallel awaits? — [Intermediate]

```javascript
// Sequential - total time = t1 + t2 (only if b depends on a)
const a = await getAccounts();
const b = await getContacts();

// Parallel - total time = max(t1, t2)
const [a2, b2] = await Promise.all([getAccounts(), getContacts()]);

// Also parallel: start both, then await
const pA = getAccounts();
const pB = getContacts();
const a3 = await pA;
const b3 = await pB;
// Caveat: if pB rejects while awaiting pA, pB's rejection may be reported
// as unhandled before you await it. Promise.all is safer.
```

---

### Q28. `await` inside `forEach` vs `for...of`? — [Intermediate]

```javascript
// BROKEN: forEach doesn't await; 'done' logs before saves complete
records.forEach(async (r) => { await save(r); });
console.log('done');

// Sequential
for (const r of records) { await save(r); }

// Parallel
await Promise.all(records.map((r) => save(r)));

// Limited concurrency (batches of 5)
for (let i = 0; i < records.length; i += 5) {
  await Promise.all(records.slice(i, i + 5).map(save));
}
```

**LWC connection:** Calling Apex in a loop is an anti-pattern — each call is a separate server round trip (and separate transaction). Prefer passing the whole list to one Apex method (bulkify).

---

### Q29. How do you handle errors with async/await? — [Basic]

```javascript
async handleSave() {
  this.isLoading = true;
  try {
    const result = await saveRecord({ record: this.record });
    this.dispatchEvent(new ShowToastEvent({ title: 'Saved', variant: 'success' }));
  } catch (error) {
    this.error = error?.body?.message ?? error.message;
  } finally {
    this.isLoading = false;
  }
}
```

Alternative "Go-style" helper to avoid nested try blocks:
```javascript
const to = (p) => p.then((d) => [null, d]).catch((e) => [e, null]);
const [err, data] = await to(getAccounts());
```

**Gotcha:** `return promise` inside try without `await` won't be caught by that try:
```javascript
async function f() {
  try { return mightReject(); }   // rejection escapes the catch
  catch (e) { /* not reached */ }
}
async function g() {
  try { return await mightReject(); } // caught
  catch (e) { /* reached */ }
}
```

---

### Q30. What is top-level await? — [Advanced]

ES2022 allows `await` at the top level of **ES modules** (not classic scripts). The module's evaluation pauses, and importers wait for it.

**LWC connection:** You won't use top-level await in LWC component modules; do async initialization in `connectedCallback` or via `@wire`.

---

### Q31. async/await vs `.then()` — which to choose? — [Basic]

Both are promises underneath. async/await reads top-to-bottom, works with try/catch and loops, and gives better stack traces. `.then` is handy for short one-off chains or when you don't want to mark the caller async. Mixing is fine; consistency within a codebase matters more.

---

## E. Error Handling Patterns

### Q32. Why doesn't try/catch catch an error thrown in a setTimeout callback? — [Intermediate]

Because the callback runs later in a different task, after the `try` block's stack frame has already completed.

```javascript
try {
  setTimeout(() => { throw new Error('boom'); }, 0);
} catch (e) {
  console.log('never reached');
}
// Uncaught Error: boom
```

Wrap the code inside the callback with try/catch, or use promises/async-await (`await sleep()` then throw → catchable).

---

### Q33. Implement retry with exponential backoff. — [Advanced]

```javascript
async function retry(fn, { retries = 3, baseDelay = 300 } = {}) {
  let lastError;
  for (let attempt = 0; attempt <= retries; attempt++) {
    try {
      return await fn();
    } catch (e) {
      lastError = e;
      if (attempt === retries) break;
      const delay = baseDelay * 2 ** attempt + Math.random() * 100; // jitter
      await new Promise((r) => setTimeout(r, delay));
    }
  }
  throw lastError;
}
```

**Caveat:** Only retry idempotent operations or transient errors (network/5xx). Don't retry a validation error from Apex.

---

### Q34. How do you add a timeout to a promise? — [Intermediate]

```javascript
function withTimeout(promise, ms) {
  let id;
  const timeout = new Promise((_, reject) => {
    id = setTimeout(() => reject(new Error(`Timed out after ${ms}ms`)), ms);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(id));
}
```

Note: the original operation keeps running — race only stops *waiting*. For fetch, use `AbortSignal.timeout(ms)` to actually cancel.

---

### Q35. How do you cancel async work? — [Advanced]

Promises themselves aren't cancellable. Use `AbortController` (fetch, addEventListener, and your own code honor it).

```javascript
const controller = new AbortController();
fetch(url, { signal: controller.signal })
  .then((r) => r.json())
  .catch((e) => { if (e.name === 'AbortError') return; throw e; });
controller.abort();

fetch(url, { signal: AbortSignal.timeout(5000) }); // built-in timeout
```

**LWC connection:** Imperative Apex calls can't be aborted from JS. To ignore stale responses, track a request id (see Q50).

---

## F. Timers, Debounce, Throttle

### Q36. setTimeout vs setInterval; how to clear them? — [Basic]

```javascript
const t = setTimeout(() => console.log('once'), 1000);
clearTimeout(t);

const i = setInterval(() => console.log('every second'), 1000);
clearInterval(i);
```

`setInterval` doesn't wait for slow callbacks and can pile up; a recursive `setTimeout` guarantees a gap between runs:

```javascript
async function poll() {
  await checkStatus();
  this._pollTimer = setTimeout(() => poll(), 5000);
}
```

**LWC connection:** Clear timers in `disconnectedCallback`, otherwise they keep running (and referencing the component) after it's removed. LWC ESLint rule `@lwc/lwc/no-async-operation` flags timers — disable per line with justification.

---

### Q37. Implement `debounce`. — [Intermediate]

Debounce: run the function only after it **stops being called** for `delay` ms.

```javascript
function debounce(fn, delay = 300) {
  let timerId;
  return function (...args) {
    clearTimeout(timerId);
    timerId = setTimeout(() => fn.apply(this, args), delay);
  };
}

const onSearch = debounce((term) => console.log('search', term), 300);
onSearch('a'); onSearch('ac'); onSearch('acm'); // only 'acm' after 300ms
```

**With leading option and cancel:**
```javascript
function debounce(fn, delay, { leading = false } = {}) {
  let timerId;
  function debounced(...args) {
    const callNow = leading && !timerId;
    clearTimeout(timerId);
    timerId = setTimeout(() => {
      timerId = null;
      if (!leading) fn.apply(this, args);
    }, delay);
    if (callNow) fn.apply(this, args);
  }
  debounced.cancel = () => { clearTimeout(timerId); timerId = null; };
  return debounced;
}
```

---

### Q38. Implement `throttle`. — [Intermediate]

Throttle: run at most **once per interval**, regardless of how often it's called.

```javascript
// Timestamp version (leading edge)
function throttle(fn, interval = 200) {
  let last = 0;
  return function (...args) {
    const now = Date.now();
    if (now - last >= interval) {
      last = now;
      fn.apply(this, args);
    }
  };
}

// Leading + trailing version (doesn't drop the final call)
function throttleTrailing(fn, interval) {
  let last = 0, timer = null, lastArgs, lastThis;
  return function (...args) {
    const now = Date.now();
    const remaining = interval - (now - last);
    lastArgs = args; lastThis = this;
    if (remaining <= 0) {
      clearTimeout(timer); timer = null;
      last = now;
      fn.apply(lastThis, lastArgs);
    } else if (!timer) {
      timer = setTimeout(() => {
        last = Date.now(); timer = null;
        fn.apply(lastThis, lastArgs);
      }, remaining);
    }
  };
}
```

---

### Q39. Debounce vs throttle — when to use which? — [Basic]

| | Debounce | Throttle |
|---|---|---|
| Fires | After quiet period | At regular intervals during activity |
| Use cases | Search-as-you-type, auto-save, resize-end, validation | Scroll handlers, infinite scroll, mousemove, button spam protection |
| Analogy | Elevator door waits until people stop entering | Machine gun with fixed fire rate |

---

### Q40. Write a debounced search in LWC. — [Intermediate]

```javascript
import { LightningElement } from 'lwc';
import searchAccounts from '@salesforce/apex/AccountController.searchAccounts';

const DELAY = 300;

export default class AccountSearch extends LightningElement {
  searchKey = '';
  accounts = [];
  error;
  _timer;

  handleKeyChange(event) {
    const value = event.target.value;
    window.clearTimeout(this._timer);
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this._timer = setTimeout(() => {
      this.searchKey = value;
      this.search();
    }, DELAY);
  }

  async search() {
    if (this.searchKey.length < 2) { this.accounts = []; return; }
    try {
      this.accounts = await searchAccounts({ searchKey: this.searchKey });
      this.error = undefined;
    } catch (e) {
      this.error = e;
      this.accounts = [];
    }
  }

  disconnectedCallback() {
    window.clearTimeout(this._timer);
  }
}
```

Points to mention: capture `event.target.value` **before** the timeout (the event object's target is fine, but capturing is clearer and avoids issues with retargeting/reuse); use an arrow so `this` is the component; clear on disconnect. Alternatively make `searchKey` a reactive `@wire` parameter (`'$searchKey'`) and let the wire re-fire after the debounce sets it.

---

## G. fetch

### Q41. How does `fetch` work? Does it reject on HTTP 404/500? — [Intermediate]

`fetch(url, options)` returns a promise resolving to a `Response`. It **rejects only on network failure** (DNS, CORS block, offline, abort). HTTP error statuses (404, 500) **resolve** — check `response.ok` (status 200-299).

```javascript
async function getJson(url) {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`HTTP ${res.status} ${res.statusText}`);
  return res.json(); // also a promise; body can be read only once
}
```

---

### Q42. POST JSON with fetch — [Basic]

```javascript
const res = await fetch('https://api.example.com/orders', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
  body: JSON.stringify({ productId: 'P1', qty: 2 }),
});
const data = await res.json();
```

---

### Q43. Can you call external APIs with `fetch` from LWC? — [Intermediate]

Yes, with conditions:
- The endpoint must be added to **CSP Trusted Sites** (with `connect-src` permitted) in Setup, otherwise the browser blocks it by Content Security Policy.
- The external server must allow **CORS** for the Salesforce origin.
- **Never put secrets/API keys in client-side JS** — anyone can read them.

For authenticated integrations, the usual answer is **call Apex, and Apex calls out** using **Named Credentials** (server-side auth, no secrets in the browser, works regardless of CORS, centralized). Use client-side fetch only for public or user-token-based APIs.

Note: you can't call the Salesforce REST API from LWC with fetch using the session — the LWC session id isn't API-enabled. Use Apex or LDS/UI API wire adapters.

---

## H. Async in LWC

### Q44. How do imperative Apex calls return promises in LWC? — [Basic]

Importing an Apex method gives a function. Calling it returns a **Promise** that resolves with the method's return value (deserialized JSON) or rejects with an error object.

```java
public with sharing class AccountController {
  @AuraEnabled(cacheable=true)
  public static List<Account> getAccounts(String industry) {
    return [SELECT Id, Name FROM Account WHERE Industry = :industry WITH USER_MODE LIMIT 50];
  }
}
```
```javascript
import getAccounts from '@salesforce/apex/AccountController.getAccounts';

// .then style
getAccounts({ industry: 'Tech' })      // params as an object; keys = Apex param names
  .then((result) => { this.accounts = result; })
  .catch((error) => { this.error = error; });

// async/await style
async loadAccounts() {
  try {
    this.accounts = await getAccounts({ industry: 'Tech' });
  } catch (error) {
    this.error = error.body?.message; // AuraHandledException message lands here
  }
}
```

Key points:
- Parameters are passed as **one object** whose keys match Apex parameter names.
- The error shape is typically `{ body: { message, ... }, status, statusText }`; for DML/page errors `body` may contain `pageErrors`/`fieldErrors`, or `body` may be an array. Use a `reduceErrors` utility.
- `cacheable=true` is **required** for `@wire`, optional for imperative. Cacheable methods cannot do DML.
- Multiple imperative calls made in the same tick may be **boxcarred** (batched into one HTTP request) by the framework, but each still runs as its own Apex transaction.

---

### Q45. @wire vs imperative Apex — when to use which? — [Intermediate]

| | `@wire` | Imperative |
|---|---|---|
| Invocation | Automatic, reactive to `$params` | Explicit call (button click, lifecycle) |
| Apex requirement | `cacheable=true` | Any `@AuraEnabled` |
| DML allowed | No | Yes (if not cacheable) |
| Returns | Stream of `{ data, error }` provisions | Promise |
| Caching | Client-side cache (LDS) | Cache only if cacheable |
| Control timing | Limited (fires when params defined and change) | Full control |
| Refresh | `refreshApex(wiredResult)` | Just call again |

Use `@wire` for read-only data that depends on reactive properties (e.g., `recordId`). Use imperative for DML, for user-triggered actions, when you need to control timing, or chain calls.

---

### Q46. How do you handle loading state and errors? — [Basic]

```html
<template>
  <template lwc:if={isLoading}>
    <lightning-spinner alternative-text="Loading"></lightning-spinner>
  </template>
  <template lwc:elseif={error}>
    <p class="slds-text-color_error">{errorMessage}</p>
  </template>
  <template lwc:else>
    <template for:each={accounts} for:item="acc">
      <p key={acc.Id}>{acc.Name}</p>
    </template>
  </template>
</template>
```
```javascript
isLoading = false;
error;
accounts = [];
get errorMessage() { return reduceErrors(this.error).join(', '); }

async connectedCallback() {
  this.isLoading = true;
  try { this.accounts = await getAccounts({ industry: 'Tech' }); }
  catch (e) { this.error = e; }
  finally { this.isLoading = false; }
}
```

---

### Q47. How do you call multiple Apex methods in parallel? — [Intermediate]

```javascript
async loadDashboard() {
  const results = await Promise.allSettled([
    getOpenCases({ accountId: this.recordId }),
    getOpportunities({ accountId: this.recordId }),
    getContacts({ accountId: this.recordId }),
  ]);
  const [cases, opps, contacts] = results.map((r) => (r.status === 'fulfilled' ? r.value : []));
  const errors = results.filter((r) => r.status === 'rejected').map((r) => r.reason);
  if (errors.length) this.showErrorToast(errors);
  Object.assign(this, { cases, opps, contacts });
}
```

Use `Promise.all` if any failure should fail the whole view; `allSettled` for partial rendering. Also consider whether a single Apex method returning a wrapper would be better (one round trip, one transaction, fewer governor-limit surprises).

---

### Q48. How do you refresh data after a DML? — [Intermediate]

- **`refreshApex(this.wiredResult)`** — re-fetch a `@wire(apexMethod)` result. You must store the **whole provisioned value**, not just `data`. Returns a promise.
  ```javascript
  wiredAccountsResult;
  @wire(getAccounts) wiredAccounts(result) {
    this.wiredAccountsResult = result;
    if (result.data) this.accounts = result.data;
  }
  async handleSave() {
    await updateAccount({ acc: this.draft });
    await refreshApex(this.wiredAccountsResult);
  }
  ```
- **`notifyRecordUpdateAvailable(recordIds)`** (from `lightning/uiRecordApi`) — tells LDS records changed server-side (e.g., via Apex) so `getRecord` wires refresh. (Replaces the deprecated `getRecordNotifyChange`.)
- **`RefreshEvent`** (`lightning/refresh`) — dispatch to ask the container (record page, standard components that support it) to refresh.
- **LDS functions** like `updateRecord`/`createRecord` automatically update the LDS cache.

---

### Q49. Can lifecycle hooks be async? — [Intermediate]

You *can* write `async connectedCallback()`, and it's common. But the engine **doesn't await** it — rendering proceeds immediately with initial values, and re-renders when the awaited code sets reactive fields. So:
- Initialize fields with safe defaults (`accounts = []`) so the first render doesn't break.
- Handle errors inside (an unhandled rejection won't surface nicely).
- Don't do async work in `renderedCallback` that sets reactive fields every time — it causes render loops. Guard with a flag.

```javascript
_initialized = false;
renderedCallback() {
  if (this._initialized) return;
  this._initialized = true;
  // one-time DOM work, e.g., loadScript for a third-party lib
}
```

`loadScript`/`loadStyle` from `lightning/platformResourceLoader` also return promises: `await Promise.all([loadScript(this, CHART_JS), loadStyle(this, CHART_CSS)]);`.

---

### Q50. How do you avoid race conditions / stale responses? — [Advanced]

User types "ac" then "acme" quickly; the "ac" response arrives **after** "acme" and overwrites the correct results.

```javascript
_requestId = 0;
async search(term) {
  const requestId = ++this._requestId;
  const result = await searchAccounts({ searchKey: term });
  if (requestId !== this._requestId) return; // stale - ignore
  this.accounts = result;
}
```

Combine with debouncing. With `@wire` and reactive params, the wire service handles this for you (it only provisions the latest config's result).

---

## I. Predict the Output — Event Loop Puzzles

> Approach: (1) run all sync code, (2) drain microtasks in FIFO order (new microtasks join the end), (3) next macrotask, repeat.

### P1. Basic ordering — [Basic]
```javascript
console.log('1');
setTimeout(() => console.log('2'), 0);
Promise.resolve().then(() => console.log('3'));
console.log('4');
```
**Output:** `1 4 3 2`
Sync first (1, 4), then microtask (3), then macrotask (2).

---

### P2. Executor is sync — [Basic]
```javascript
console.log('A');
new Promise((resolve) => {
  console.log('B');
  resolve();
  console.log('C');
}).then(() => console.log('D'));
console.log('E');
```
**Output:** `A B C E D`
The executor runs synchronously; `resolve()` doesn't stop execution; `.then` is a microtask.

---

### P3. Microtasks inside macrotasks — [Intermediate]
```javascript
setTimeout(() => {
  console.log('t1');
  Promise.resolve().then(() => console.log('p-in-t1'));
}, 0);
setTimeout(() => console.log('t2'), 0);
Promise.resolve().then(() => console.log('p1'));
```
**Output:** `p1 t1 p-in-t1 t2`
After macrotask t1, microtasks drain **before** t2.

---

### P4. async/await ordering — [Intermediate]
```javascript
async function foo() {
  console.log('foo start');
  await bar();
  console.log('foo end');
}
async function bar() { console.log('bar'); }
console.log('script start');
foo();
console.log('script end');
```
**Output:** `script start, foo start, bar, script end, foo end`
Code before (and the expression of) the first `await` runs synchronously; the continuation is a microtask.

---

### P5. Classic interview mix — [Intermediate]
```javascript
console.log('1');
setTimeout(() => console.log('2'), 0);
async function run() {
  console.log('3');
  await null;
  console.log('4');
}
run();
Promise.resolve().then(() => console.log('5'));
console.log('6');
```
**Output:** `1 3 6 4 5 2`
Microtask order follows queue order: `run`'s continuation was queued (at `await null`) before the `.then(5)` was queued.

---

### P6. Chained thens interleave — [Advanced]
```javascript
Promise.resolve()
  .then(() => console.log('a1'))
  .then(() => console.log('a2'))
  .then(() => console.log('a3'));
Promise.resolve()
  .then(() => console.log('b1'))
  .then(() => console.log('b2'));
```
**Output:** `a1 b1 a2 b2 a3`
Each `.then` in a chain is only queued when the previous one finishes, so the two chains alternate.

---

### P7. setTimeout delays — [Basic]
```javascript
setTimeout(() => console.log('100ms'), 100);
setTimeout(() => console.log('0ms'), 0);
setTimeout(() => console.log('10ms'), 10);
```
**Output:** `0ms 10ms 100ms`

---

### P8. Closure + var + setTimeout — [Basic]
```javascript
for (var i = 1; i <= 3; i++) {
  setTimeout(() => console.log(i), i * 100);
}
```
**Output:** `4 4 4` (one shared `i`, which is 4 after the loop). With `let`: `1 2 3`.

---

### P9. finally and passthrough — [Intermediate]
```javascript
Promise.resolve('ok')
  .finally(() => { console.log('finally'); return 'ignored'; })
  .then((v) => console.log(v));

Promise.reject(new Error('bad'))
  .finally(() => console.log('finally2'))
  .catch((e) => console.log(e.message));
```
**Output:** `finally finally2 ok bad`
Both `finally` callbacks run in the first microtask round (in queue order). The `then`/`catch` continuations come one round later; `finally` passes through the original value/reason.

> Strictly, `.finally` adds extra internal promise steps, so its downstream callbacks can be delayed by more than one tick relative to plain `.then`s. With only these two chains, the relative order shown is still `finally, finally2, ok, bad`.

---

### P10. Error in then, recovery — [Intermediate]
```javascript
Promise.resolve(1)
  .then((v) => { throw new Error('fail ' + v); })
  .then(() => console.log('skipped'))
  .catch((e) => { console.log(e.message); return 2; })
  .then((v) => console.log('after catch', v));
```
**Output:** `fail 1`, `after catch 2`
A throw skips subsequent `.then`s until a `.catch`; the catch returns a value, recovering the chain.

---

### P11. Returning a promise from then (extra ticks) — [Advanced]
```javascript
Promise.resolve()
  .then(() => { console.log('A'); return Promise.resolve('B'); })
  .then((v) => console.log(v));

Promise.resolve()
  .then(() => console.log('1'))
  .then(() => console.log('2'))
  .then(() => console.log('3'))
  .then(() => console.log('4'));
```
**Output:** `A 1 2 3 B 4`
Returning a *promise* (thenable) from a `.then` handler costs **two extra microtask ticks** to adopt its state (one NewPromiseResolveThenableJob + one `.then` on it). This is a well-known "advanced" puzzle; explain the extra ticks rather than memorizing.

---

### P12. await on a resolved promise vs then — [Advanced]
```javascript
async function f() {
  console.log('f1');
  await Promise.resolve();
  console.log('f2');
}
f();
Promise.resolve().then(() => console.log('p1')).then(() => console.log('p2'));
console.log('sync');
```
**Output:** `f1 sync f2 p1 p2`
Since ES2019 ("await optimization"), `await nativePromise` takes just one tick, so `f2` is queued first, before `p1`.

---

### P13. queueMicrotask and nested timers — [Intermediate]
```javascript
setTimeout(() => console.log('timeout'), 0);
queueMicrotask(() => {
  console.log('micro 1');
  queueMicrotask(() => console.log('micro 2'));
});
console.log('sync');
```
**Output:** `sync micro 1 micro 2 timeout`
Microtasks added during draining still run before the next macrotask.

---

### P14. try/catch with un-awaited promise — [Intermediate]
```javascript
async function test() {
  try {
    Promise.reject(new Error('oops'));
    console.log('after');
  } catch (e) {
    console.log('caught', e.message);
  }
}
test();
```
**Output:** `after`, then an **Uncaught (in promise) Error: oops** (unhandled rejection). Without `await`, the rejection isn't thrown into the try block.

---

### P15. Everything together — [Advanced]
```javascript
console.log('start');
setTimeout(() => console.log('timeout 1'), 0);
const p = new Promise((resolve) => {
  console.log('executor');
  setTimeout(() => {
    console.log('timeout 2');
    resolve('resolved');
  }, 0);
});
p.then((v) => console.log(v));
(async () => {
  console.log('iife');
  const v = await p;
  console.log('awaited', v);
})();
Promise.resolve().then(() => console.log('micro'));
console.log('end');
```
**Output:**
```
start
executor
iife
end
micro
timeout 1
timeout 2
resolved
awaited resolved
```
`p` only resolves inside timeout 2; both the `.then` and the `await` were registered on `p` in that order, so they run in that order in the microtask drain after timeout 2.

---

## Quick Revision Cheat Sheet

- Sync → all microtasks → (render) → one macrotask → all microtasks → ...
- Microtasks: promise callbacks, `await` continuations, `queueMicrotask`, MutationObserver.
- Promise executor is sync; `.then` callbacks are always async.
- `all` fail-fast, `allSettled` never rejects, `race` first settled, `any` first fulfilled / AggregateError.
- `forEach` doesn't await. Use `for...of` (sequential) or `Promise.all(map)` (parallel).
- `fetch` doesn't reject on 404/500 — check `res.ok`.
- Imperative Apex = function returning a Promise; params in one object; errors in `error.body.message`.
- `@wire` needs `cacheable=true`; refresh with `refreshApex(wholeResult)`.
- Debounce = wait for quiet; throttle = max rate. Clear timers in `disconnectedCallback`.
