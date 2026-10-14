# 01 - JavaScript Core Concepts (for LWC Interviews)

> Target: Salesforce developer with ~2 years of experience interviewing for 3+ year roles (October 2026).
> LWC is "just" modern JavaScript (ES2015+) running in the browser with Web Components. Interviewers at the 3+ year level expect you to explain *why* JS behaves the way it does, not just *what* to type.

Difficulty tags: **[Basic]** = must answer instantly, **[Intermediate]** = expected at 3 yrs, **[Advanced]** = differentiator.

---

## Table of Contents

**A. Variables, Hoisting, Scope**
- Q1. var vs let vs const
- Q2. What is hoisting?
- Q3. What is the Temporal Dead Zone (TDZ)?
- Q4. Function declaration vs function expression hoisting
- Q5. Types of scope in JavaScript
- Q6. Does `const` make an object immutable?
- Q7. What is shadowing? Illegal shadowing?

**B. Closures**
- Q8. What is a closure?
- Q9. Practical uses of closures
- Q10. Closures in loops (var vs let)
- Q11. Closures and memory leaks

**C. `this` Binding**
- Q12. How is `this` determined?
- Q13. Arrow functions vs regular functions
- Q14. call, apply, bind
- Q15. `this` in LWC event handlers
- Q16. `this` inside setTimeout / promise callbacks in LWC
- Q17. Losing `this` when passing methods as callbacks

**D. Prototypes and Classes**
- Q18. What is the prototype chain?
- Q19. `__proto__` vs `prototype`
- Q20. ES6 classes - syntactic sugar?
- Q21. Getters and setters (and why LWC uses them)
- Q22. Static members and private fields (#)
- Q23. `super` and extending LightningElement
- Q24. Object.create vs `new`

**E. Equality, Types, Coercion**
- Q25. Primitive types vs reference types
- Q26. `==` vs `===`
- Q27. Truthy and falsy values
- Q28. Type coercion examples
- Q29. `typeof` quirks
- Q30. NaN, Number.isNaN vs isNaN
- Q31. `Object.is`

**F. Copying, Spread/Rest, Destructuring**
- Q32. Shallow vs deep copy
- Q33. structuredClone vs JSON.parse(JSON.stringify())
- Q34. Spread vs rest
- Q35. Destructuring (objects, arrays, defaults, rename, nested)
- Q36. Why must you copy @wire data before modifying it?

**G. Modern Syntax**
- Q37. Template literals and tagged templates
- Q38. Optional chaining `?.`
- Q39. Nullish coalescing `??` vs `||`
- Q40. Default parameters
- Q41. Short-circuit and logical assignment (`&&=`, `||=`, `??=`)

**H. Modules**
- Q42. ES modules: named vs default export
- Q43. How LWC uses modules (`lwc`, `@salesforce/*`, `c/` imports)
- Q44. Sharing utility code between LWCs (service components)

**I. Arrays**
- Q45. map vs forEach
- Q46. filter, find, findIndex, some, every
- Q47. reduce - explain with examples
- Q48. sort - pitfalls
- Q49. flat and flatMap
- Q50. Mutating vs non-mutating array methods
- Q51. includes vs indexOf; Array.from; Array.isArray

**J. Objects, Set, Map, JSON**
- Q52. Object.keys / values / entries / fromEntries
- Q53. Object.freeze vs Object.seal
- Q54. Object.assign
- Q55. Set and its uses
- Q56. Map vs plain object
- Q57. WeakMap / WeakSet
- Q58. JSON.stringify and JSON.parse - gotchas
- Q59. Iterating objects: for...in vs for...of
- Q60. Symbols (brief)

---

## A. Variables, Hoisting, Scope

### Q1. What is the difference between `var`, `let`, and `const`? — [Basic]

| Feature | `var` | `let` | `const` |
|---|---|---|---|
| Scope | Function | Block | Block |
| Hoisted | Yes, initialized to `undefined` | Yes, but uninitialized (TDZ) | Yes, but uninitialized (TDZ) |
| Re-declare in same scope | Allowed | SyntaxError | SyntaxError |
| Re-assign | Allowed | Allowed | Not allowed (TypeError) |
| Creates property on global object (top level script) | Yes (`window.x`) | No | No |
| Must initialize at declaration | No | No | Yes |

```javascript
function demo() {
  if (true) {
    var a = 1;
    let b = 2;
    const c = 3;
  }
  console.log(a); // 1  (function scoped)
  console.log(b); // ReferenceError: b is not defined
}
```

**Best practice:** Default to `const`; use `let` only when you reassign; avoid `var`. LWC code is linted by `@lwc/eslint-plugin-lwc` and the Salesforce ESLint configs which flag `var` usage in many setups.

**Follow-up:** *Can you push into a const array?* Yes: `const arr = []; arr.push(1);` works. `const` prevents rebinding the variable, not mutating the value.

---

### Q2. What is hoisting? — [Basic]

Hoisting is the behavior where declarations are processed during the *creation phase* of an execution context, before code runs. It looks as if declarations are "moved to the top" of their scope.

- `var` declarations are hoisted and initialized to `undefined`.
- `let`/`const`/`class` declarations are hoisted but **not initialized** (they live in the TDZ).
- Function declarations are hoisted **with their body**.

```javascript
console.log(x); // undefined
var x = 5;

console.log(y); // ReferenceError: Cannot access 'y' before initialization
let y = 10;

greet(); // "hi" - works
function greet() { console.log('hi'); }
```

**Follow-up:** *Are classes hoisted?* Yes, but like `let`, they are in the TDZ. `new Foo()` before `class Foo {}` throws ReferenceError.

---

### Q3. What is the Temporal Dead Zone (TDZ)? — [Intermediate]

The TDZ is the period between entering a scope and the line where a `let`/`const`/`class` variable is initialized. Accessing the variable in that window throws a `ReferenceError`.

```javascript
let x = 'outer';
function test() {
  console.log(x); // ReferenceError, NOT 'outer'
  let x = 'inner';
}
test();
```

Why? The inner `x` is hoisted to the top of `test`'s scope, shadowing the outer `x`, but is uninitialized until its declaration line.

```javascript
// typeof is NOT safe in the TDZ
typeof undeclaredVar; // "undefined"
typeof tdzVar;        // ReferenceError
let tdzVar = 1;
```

**Follow-up:** *Why does TDZ exist?* To catch bugs from using variables before they are set and to make `const` semantics sound (a const should never be observed with two different values).

---

### Q4. Function declaration vs function expression — how does hoisting differ? — [Basic]

```javascript
sayHi();      // works
sayBye();     // TypeError: sayBye is not a function  (var is undefined)
sayLater();   // ReferenceError (TDZ)

function sayHi() { console.log('Hi'); }
var sayBye = function () { console.log('Bye'); };
const sayLater = () => console.log('Later');
```

- Declarations: fully hoisted.
- `var` expressions: variable hoisted as `undefined`, so calling it is a TypeError.
- `let`/`const` expressions: TDZ, so ReferenceError.

---

### Q5. What types of scope exist in JavaScript? — [Basic]

1. **Global scope** — accessible everywhere.
2. **Module scope** — top-level of an ES module (every LWC `.js` file is a module). Variables are private to that file unless exported.
3. **Function scope** — `var` and function parameters.
4. **Block scope** — `let`/`const`/`class` inside `{}`.
5. **Lexical scope** — scope is determined by *where code is written*, not where it is called. This is what makes closures work.

```javascript
const a = 'global-ish (module)';
function outer() {
  const b = 'outer';
  function inner() {
    const c = 'inner';
    console.log(a, b, c); // all accessible via scope chain
  }
  inner();
}
```

**LWC connection:** A `const` declared at the top of an LWC JS file (outside the class) is module scoped and shared by **all instances** of that component on the page. Use it for constants; never use it for per-instance state.

```javascript
const PAGE_SIZE = 10;       // fine - constant shared across instances
let selectedIds = [];       // BUG - shared across every instance of the component

export default class MyList extends LightningElement {
  selected = [];            // correct - per instance
}
```

---

### Q6. Does `const` make an object immutable? — [Basic]

No. `const` makes the **binding** immutable. The object can still be mutated.

```javascript
const acc = { Name: 'Acme' };
acc.Name = 'Globex';     // allowed
acc = {};                // TypeError: Assignment to constant variable.
```

To make the object itself immutable (shallowly), use `Object.freeze(acc)`. See Q53.

---

### Q7. What is variable shadowing? What is illegal shadowing? — [Intermediate]

Shadowing: an inner scope declares a variable with the same name as an outer one; the inner one "hides" the outer.

```javascript
let x = 1;
{ let x = 2; console.log(x); } // 2
console.log(x);                // 1
```

Illegal shadowing: shadowing a `let` with a `var` in an inner block — because `var` would leak to the function scope where `let x` already exists.

```javascript
function f() {
  let x = 1;
  {
    var x = 2; // SyntaxError: Identifier 'x' has already been declared
  }
}
```

Shadowing `var` with `let` is fine.

---

## B. Closures

### Q8. What is a closure? — [Basic]

A closure is a function bundled together with references to its surrounding lexical environment. An inner function "remembers" variables of its outer function even after the outer function has returned.

```javascript
function makeCounter() {
  let count = 0;           // private state
  return function () {
    count++;
    return count;
  };
}
const counter = makeCounter();
counter(); // 1
counter(); // 2
const other = makeCounter();
other();   // 1 - separate closure, separate count
```

**Key point for interviews:** Closures capture *variables* (references to bindings), not *values* at the time of creation.

---

### Q9. What are practical uses of closures? — [Intermediate]

1. **Data privacy / encapsulation** (module pattern).
2. **Function factories** (`makeMultiplier(2)`).
3. **Memoization** (cache lives in closure).
4. **Debounce / throttle** (timer id lives in closure).
5. **Partial application / currying.**
6. **Event handlers that remember context.**

```javascript
function makeMultiplier(factor) {
  return (n) => n * factor;
}
const double = makeMultiplier(2);
double(5); // 10

function once(fn) {
  let called = false, result;
  return function (...args) {
    if (!called) { called = true; result = fn.apply(this, args); }
    return result;
  };
}
```

**LWC connection:** Debounced search inputs in LWC rely on a closure (or a class field) holding the timeout id. The classic Salesforce sample uses `this.delayTimeout` + `clearTimeout`.

---

### Q10. Explain the classic closure-in-a-loop problem. — [Intermediate]

```javascript
for (var i = 0; i < 3; i++) {
  setTimeout(() => console.log(i), 0);
}
// 3 3 3

for (let i = 0; i < 3; i++) {
  setTimeout(() => console.log(i), 0);
}
// 0 1 2
```

**Why:** `var i` is a single function-scoped binding; all three callbacks close over the same `i`, which is `3` by the time they run. `let` creates a **new binding per iteration**, so each callback captures its own `i`.

**Pre-ES6 fix (IIFE):**
```javascript
for (var i = 0; i < 3; i++) {
  (function (j) {
    setTimeout(() => console.log(j), 0);
  })(i);
}
```

Also fixable with `setTimeout(console.log, 0, i)` — extra args to setTimeout are passed to the callback.

---

### Q11. Can closures cause memory leaks? — [Advanced]

Yes, indirectly. As long as a closure is reachable, every variable it references stays alive. Common leaks:

- Event listeners added to `window`/`document` that are never removed; the handler closes over a component and keeps it alive.
- Long-lived timers (`setInterval`) referencing component state.
- Caches in module scope that grow without bound.

**LWC connection:** If you call `window.addEventListener('resize', this.handler)` in `connectedCallback`, you **must** remove it in `disconnectedCallback`, using the **same function reference**:

```javascript
connectedCallback() {
  this._onResize = this.handleResize.bind(this);
  window.addEventListener('resize', this._onResize);
}
disconnectedCallback() {
  window.removeEventListener('resize', this._onResize);
  clearInterval(this._pollId);
}
```

---

## C. `this` Binding

### Q12. How is the value of `this` determined? — [Intermediate]

For **regular functions**, `this` is determined by **how the function is called** (call site), in this priority order:

1. **`new` binding** — `new Foo()` → `this` is the new object.
2. **Explicit binding** — `fn.call(obj)`, `fn.apply(obj)`, `fn.bind(obj)` → `this` is `obj`.
3. **Implicit binding** — `obj.fn()` → `this` is `obj`.
4. **Default binding** — plain `fn()` → `undefined` in strict mode, global object in sloppy mode.

**Arrow functions** ignore all of these — they take `this` lexically from the enclosing scope.

```javascript
'use strict';
const obj = {
  name: 'obj',
  regular() { return this?.name; },
  arrow: () => this?.name,
};
obj.regular();          // 'obj'
const r = obj.regular;
r();                    // undefined (default binding, strict mode)
obj.arrow();            // undefined (module/global this, not obj)
```

**Note:** ES modules and class bodies are always in strict mode. LWC files are ES modules, so default binding gives `undefined`, not `window`.

---

### Q13. Arrow functions vs regular functions — what are the differences? — [Basic]

| | Regular function | Arrow function |
|---|---|---|
| `this` | Dynamic (call site) | Lexical (inherited) |
| `arguments` object | Yes | No (use rest `...args`) |
| Can be used with `new` | Yes | No (TypeError) |
| Has `prototype` | Yes | No |
| `call/apply/bind` change `this` | Yes | No (ignored) |
| Good for object methods | Yes | Usually no |
| Good for callbacks needing outer `this` | Needs bind | Yes |

```javascript
class Timer {
  seconds = 0;
  startRegular() {
    setInterval(function () { this.seconds++; }, 1000); // this is undefined -> TypeError
  }
  startArrow() {
    setInterval(() => { this.seconds++; }, 1000);       // this is the instance
  }
}
```

---

### Q14. Explain `call`, `apply`, and `bind`. — [Basic]

```javascript
function greet(greeting, punct) {
  return `${greeting}, ${this.name}${punct}`;
}
const user = { name: 'Asha' };

greet.call(user, 'Hello', '!');      // args individually
greet.apply(user, ['Hello', '!']);   // args as array
const bound = greet.bind(user, 'Hi');// returns new function, partially applied
bound('?');                          // "Hi, Asha?"
```

- `call`/`apply` invoke immediately.
- `bind` returns a new function with `this` permanently set (cannot be re-bound, except by `new`).

**Follow-up:** *Write a bind polyfill.* See file 04.

---

### Q15. How does `this` work in LWC event handlers? — [Intermediate]

In an LWC template, `onclick={handleClick}` references a class method. **The LWC engine invokes template event handlers with `this` bound to the component instance**, so a regular class method works:

```html
<template>
  <lightning-button label="Save" onclick={handleSave}></lightning-button>
</template>
```
```javascript
export default class AccountForm extends LightningElement {
  recordName = 'Acme';
  handleSave(event) {
    console.log(this.recordName); // works - engine binds this
  }
}
```

**Where it breaks:** when *you* attach handlers manually with `addEventListener`, or pass a method as a callback.

```javascript
connectedCallback() {
  // Inside the component, this.template.addEventListener / this.addEventListener
  // callback 'this' would be the element the listener is attached to for
  // regular functions in plain DOM - so use an arrow or bind:
  this.template.addEventListener('keydown', this.handleKey);          // risky
  this.template.addEventListener('keydown', (e) => this.handleKey(e));// safe
}
```

*Note:* For `this.addEventListener` on the host, LWC's own wrapping can preserve context in some cases, but relying on that is fragile — using an arrow function or storing a bound reference is the safe, reviewable pattern, especially for `window`/`document` listeners.

---

### Q16. What happens to `this` inside `setTimeout` or `.then()` in an LWC? — [Intermediate]

```javascript
handleClick() {
  // WRONG: regular function -> this is undefined (strict mode)
  setTimeout(function () {
    this.isLoading = false; // TypeError: Cannot set properties of undefined
  }, 500);

  // RIGHT: arrow function inherits this from handleClick
  setTimeout(() => { this.isLoading = false; }, 500);

  getAccounts()
    .then((result) => { this.accounts = result; })   // arrow - correct
    .catch((error) => { this.error = error; });
}
```

**Note:** LWC lint rules (`@lwc/lwc/no-async-operation`) flag `setTimeout`/`setInterval`; you add an `// eslint-disable-next-line` with a justification when it is genuinely needed (e.g., debounce).

---

### Q17. Why do we "lose" `this` when passing a method as a callback? — [Intermediate]

Because passing `obj.method` passes only the function reference; the call site later is a plain call, so implicit binding is lost.

```javascript
class Cart {
  items = [1, 2];
  count() { return this.items.length; }
}
const c = new Cart();
const fn = c.count;
fn(); // TypeError: Cannot read properties of undefined (reading 'items')

// Fixes:
const f1 = c.count.bind(c);
const f2 = () => c.count();
class Cart2 { items = []; count = () => this.items.length; } // class field arrow
```

**LWC connection:** `this.items.map(this.formatRow)` — if `formatRow` uses `this`, it will fail. Use `this.items.map((r) => this.formatRow(r))` or pass `thisArg`: `this.items.map(this.formatRow, this)`.

---

## D. Prototypes and Classes

### Q18. What is the prototype chain? — [Intermediate]

Every object has an internal link `[[Prototype]]` to another object (or `null`). When you access a property, JS looks on the object itself, then its prototype, then the prototype's prototype, until `null`. That chain is the prototype chain; it is how inheritance works in JS.

```javascript
const animal = { eats: true };
const dog = Object.create(animal);
dog.barks = true;
dog.eats;                         // true (from prototype)
Object.getPrototypeOf(dog) === animal; // true
dog.hasOwnProperty('eats');       // false

const arr = [];
// arr -> Array.prototype -> Object.prototype -> null
```

---

### Q19. `__proto__` vs `prototype`? — [Intermediate]

- `prototype` is a property on **constructor functions/classes**. It is the object that will become the `[[Prototype]]` of instances created with `new`.
- `__proto__` is a (legacy) accessor on **every object** exposing its `[[Prototype]]`. Prefer `Object.getPrototypeOf` / `Object.setPrototypeOf`.

```javascript
function Person(name) { this.name = name; }
Person.prototype.hello = function () { return 'Hi ' + this.name; };
const p = new Person('Ravi');
p.__proto__ === Person.prototype;             // true
Object.getPrototypeOf(p) === Person.prototype;// true
```

**What `new` does:** (1) creates an empty object, (2) sets its `[[Prototype]]` to `Constructor.prototype`, (3) calls the constructor with `this` = the new object, (4) returns the object unless the constructor returns another object.

---

### Q20. Are ES6 classes just syntactic sugar? — [Intermediate]

Mostly — classes are built on prototypes — but with real differences:

- Class bodies are always strict mode.
- Classes are not callable without `new` (TypeError).
- Class declarations are in the TDZ (not usable before declaration).
- Methods are non-enumerable.
- Support `super`, `extends`, `static`, private `#fields`, and class fields — which have no exact ES5 equivalent.

```javascript
class Shape {
  constructor(name) { this.name = name; }
  describe() { return `I am a ${this.name}`; }
}
class Circle extends Shape {
  constructor(r) { super('circle'); this.r = r; }
  area() { return Math.PI * this.r ** 2; }
}
typeof Circle; // 'function'
```

**LWC connection:** Every component is `export default class X extends LightningElement`. `LightningElement` ultimately extends `HTMLElement` behavior, so your component *is* a custom element.

---

### Q21. Explain getters and setters. Why are they common in LWC? — [Intermediate]

Getters compute a value on access; setters run logic on assignment.

```javascript
export default class OppSummary extends LightningElement {
  _amount;

  @api
  get amount() { return this._amount; }
  set amount(value) {
    this._amount = value;
    this.isLarge = value > 100000;   // react to parent changes
  }

  get formattedAmount() {            // derived value for template
    return `$${(this._amount ?? 0).toLocaleString()}`;
  }

  get hasRecords() {                 // template conditionals need a property
    return this.records?.length > 0;
  }
}
```

**LWC connection:**
- Templates do **not** allow expressions (`{a > b}` is invalid), so you use getters for derived values. (Newer LWC releases have been previewing complex template expressions, but getters remain the standard, interview-safe answer.)
- `@api` setter is the standard way to react to a parent changing a public property.
- If you decorate a getter/setter pair with `@api`, put the decorator on **one** of them (by convention the getter).

---

### Q22. Static members and private fields — [Intermediate]

```javascript
class IdGen {
  static #counter = 0;          // private static field
  #secret = 'x';                // private instance field
  static next() { return ++IdGen.#counter; }
  reveal() { return this.#secret; }
}
IdGen.next();         // 1
new IdGen().#secret;  // SyntaxError outside the class
```

- `static`: belongs to the class, not instances.
- `#private`: truly private (enforced by the language), unlike the `_underscore` convention.

**LWC connection:** LWC convention uses `_underscore` backing fields for setters. Native `#private` fields are supported in modern LWC, but `_` remains common in Salesforce codebases and samples.

---

### Q23. What does `super` do? Why must the constructor call `super()` first in LWC? — [Intermediate]

`super()` calls the parent constructor; `super.method()` calls a parent method. In a derived class, `this` is not available until `super()` runs — accessing `this` before throws a ReferenceError.

```javascript
export default class MyCmp extends LightningElement {
  constructor() {
    super();            // must be first
    this.state = {};
  }
}
```

**LWC rules for constructor:** call `super()` first, don't inspect element attributes or children (they don't exist yet), don't use `return` (except early `return;`), don't call `document.write`/`document.open`. Prefer `connectedCallback` for initialization logic.

---

### Q24. `Object.create` vs `new`? — [Advanced]

- `Object.create(proto, descriptors?)` creates an object with the given prototype **without running any constructor**. `Object.create(null)` gives an object with no prototype (useful as a pure dictionary — no inherited `toString`, `constructor` keys).
- `new F()` creates an object with `F.prototype` as prototype **and runs** `F`.

```javascript
const dict = Object.create(null);
dict.toString; // undefined - safe for arbitrary keys like "constructor"
```

---

## E. Equality, Types, Coercion

### Q25. Primitive vs reference types? — [Basic]

**Primitives (7):** `string`, `number`, `bigint`, `boolean`, `undefined`, `symbol`, `null`. Immutable, compared by value.

**Reference types:** objects (including arrays, functions, dates, maps). Variables hold a reference; comparison is by reference.

```javascript
let a = 'x'; let b = a; b = 'y'; // a still 'x'
const o1 = { v: 1 }; const o2 = o1; o2.v = 2; // o1.v is 2
[1] === [1]; // false - different references
```

**LWC connection:** LWC reactivity on a `@track`/plain field triggers on **reassignment**. Since Spring '20, all fields are reactive, but mutation inside a plain object/array field is only observed if the field is decorated with `@track` (or you reassign a new object). Safe habit: `this.items = [...this.items, newItem];`.

---

### Q26. `==` vs `===`? — [Basic]

- `===` (strict): no type conversion; types must match and values must match.
- `==` (loose): performs type coercion before comparing (Abstract Equality algorithm).

```javascript
0 == '0';            // true
0 === '0';           // false
null == undefined;   // true
null === undefined;  // false
null == 0;           // false  (null only == undefined)
'' == 0;             // true
[] == false;         // true  ([] -> '' -> 0; false -> 0)
NaN == NaN;          // false
```

**Rule:** Always use `===`. Only acceptable `==` idiom: `x == null` to check for both `null` and `undefined` (many teams still prefer `x === null || x === undefined` or `??`).

---

### Q27. List the falsy values. — [Basic]

Exactly these are falsy: `false`, `0`, `-0`, `0n`, `''` (empty string), `null`, `undefined`, `NaN`. (Plus the legacy `document.all` oddity.)

Everything else is truthy, including: `'0'`, `'false'`, `' '`, `[]`, `{}`, `function(){}`, `new Boolean(false)`, `Infinity`.

```javascript
if ([]) console.log('arrays are truthy');      // logs
if ([].length) console.log('never');           // 0 is falsy
```

**LWC connection:** `<template lwc:if={records}>` will render for an **empty array** because `[]` is truthy. Use a getter: `get hasRecords() { return this.records?.length > 0; }`.

---

### Q28. Give examples of type coercion. — [Intermediate]

```javascript
'5' + 3;        // '53'   (+ with a string -> string concatenation)
'5' - 3;        // 2      (- forces numeric)
'5' * '2';      // 10
true + 1;       // 2
[] + [];        // ''
[] + {};        // '[object Object]'
1 + null;       // 1      (null -> 0)
1 + undefined;  // NaN
'3' > '12';     // true   (string comparison, '3' > '1')
3 > '12';       // false  (numeric)
+'';            // 0
+'abc';         // NaN
!!'false';      // true
```

**Explicit conversion** (preferred): `Number(x)`, `String(x)`, `Boolean(x)`, `parseInt(x, 10)`, `parseFloat(x)`.

**LWC connection:** `event.target.value` from `lightning-input` is a **string** even for `type="number"`. `this.qty + event.target.value` concatenates. Convert: `Number(event.target.value)`.

---

### Q29. What are the quirks of `typeof`? — [Basic]

```javascript
typeof null;          // 'object'   (historical bug)
typeof [];            // 'object'   -> use Array.isArray
typeof function(){};  // 'function'
typeof class {};      // 'function'
typeof NaN;           // 'number'
typeof undefined;     // 'undefined'
typeof undeclared;    // 'undefined' (no error)
typeof 10n;           // 'bigint'
typeof Symbol();      // 'symbol'
```

---

### Q30. What is `NaN`? `isNaN` vs `Number.isNaN`? — [Intermediate]

`NaN` = "Not a Number", result of invalid numeric operations. It is the only value not equal to itself.

```javascript
NaN === NaN;            // false
isNaN('hello');         // true  (coerces 'hello' -> NaN first)
Number.isNaN('hello');  // false (no coercion; only true for actual NaN)
Number.isNaN(NaN);      // true
```

Prefer `Number.isNaN`. Similarly prefer `Number.isFinite` over global `isFinite`.

---

### Q31. What is `Object.is`? — [Intermediate]

Same-value equality. Like `===` except:

```javascript
Object.is(NaN, NaN); // true   (=== gives false)
Object.is(0, -0);    // false  (=== gives true)
```

Used internally by React/state libraries for change detection. `Array.prototype.includes` uses SameValueZero (NaN equals NaN, but +0 equals -0).

---

## F. Copying, Spread/Rest, Destructuring

### Q32. Shallow copy vs deep copy? — [Basic]

- **Shallow copy:** new top-level object; nested objects are still shared references.
- **Deep copy:** recursively copies everything; no shared references.

```javascript
const original = { name: 'Acme', address: { city: 'Pune' } };

const shallow = { ...original };         // or Object.assign({}, original)
shallow.address.city = 'Delhi';
original.address.city;                   // 'Delhi' - shared!

const deep = structuredClone(original);
deep.address.city = 'Mumbai';
original.address.city;                   // still 'Delhi'
```

Shallow copy methods: spread `{...o}` / `[...a]`, `Object.assign`, `Array.from`, `arr.slice()`, `arr.concat()`.

---

### Q33. `structuredClone` vs `JSON.parse(JSON.stringify())`? — [Intermediate]

| | JSON round-trip | `structuredClone` |
|---|---|---|
| Functions | Dropped | Throws DataCloneError |
| `undefined` values | Dropped from objects (null in arrays) | Preserved |
| `Date` | Becomes string | Preserved as Date |
| `Map`/`Set` | Become `{}` | Preserved |
| `NaN`/`Infinity` | Become `null` | Preserved |
| Circular refs | Throws TypeError | Supported |
| Class instances | Become plain objects | Become plain objects (prototype lost) |

**LWC connection:** `JSON.parse(JSON.stringify(data))` is the very common Salesforce idiom for copying `@wire` results since Apex/record data is JSON-safe. `structuredClone` is available in modern browsers; under Lightning Web Security availability is generally fine, but the JSON trick is what most interviewers expect you to know.

---

### Q34. Spread vs rest? — [Basic]

Same `...` syntax, opposite roles:
- **Spread** expands an iterable/object into elements/properties.
- **Rest** collects remaining elements/properties/arguments into one.

```javascript
// Spread
const a = [1, 2]; const b = [...a, 3];           // [1,2,3]
const o = { x: 1 }; const p = { ...o, y: 2 };    // {x:1,y:2}
Math.max(...a);                                   // 2

// Rest
function sum(...nums) { return nums.reduce((s, n) => s + n, 0); }
const [first, ...others] = [1, 2, 3];             // others = [2,3]
const { Id, ...fields } = { Id: '001', Name: 'A', Phone: '1' }; // fields = {Name, Phone}
```

Rest must be the **last** parameter/element. Object spread: later keys win (`{...defaults, ...overrides}`).

---

### Q35. Explain destructuring with defaults, renaming, and nesting. — [Basic]

```javascript
const account = { Name: 'Acme', Owner: { Name: 'Raj' }, Industry: undefined };

const { Name, Industry = 'Unknown' } = account;     // default applies to undefined only
const { Name: accName } = account;                  // rename
const { Owner: { Name: ownerName } } = account;     // nested
const [x, , z = 9] = [1, 2];                        // skip and default -> x=1, z=9

// Swap
let m = 1, n = 2;
[m, n] = [n, m];

// Function params
function render({ title, size = 'medium' } = {}) { /* ... */ }
```

**LWC connection:** The standard `@wire` function pattern:

```javascript
@wire(getRecord, { recordId: '$recordId', fields: FIELDS })
wiredRecord({ error, data }) {
  if (data) { this.record = data; }
  else if (error) { this.error = error; }
}
```

and in handlers: `const { name, value } = event.target;` and `const { recordId } = event.detail;`.

---

### Q36. Why do you need to copy `@wire` data before modifying it? — [Intermediate]

Data delivered by `@wire` (and Lightning Data Service caches) is **read-only / frozen** (proxied). Mutating it throws an error such as "Cannot assign to read only property" (or fails silently depending on context). You must copy before changing.

```javascript
@wire(getContacts)
wiredContacts({ data, error }) {
  if (data) {
    // data[0].Name = 'x';  // error: read-only
    this.contacts = data.map((c) => ({ ...c, rowUrl: `/lightning/r/Contact/${c.Id}/view` }));
  }
}
```

Note `{...c}` is a shallow copy — nested objects (like `c.Account`) are still read-only. Deep copy with `JSON.parse(JSON.stringify(data))` if you need to mutate nested data.

**Follow-up:** *Is imperative Apex data also frozen?* Data returned from imperative Apex is not cached by LDS the same way, and in practice is generally mutable, but treating it immutably (copy-then-modify) is good practice. If the method is `cacheable=true`, the results can be cached client-side, and immutable handling is the safe default.

---

## G. Modern Syntax

### Q37. Template literals and tagged templates — [Basic]

```javascript
const name = 'Acme';
const msg = `Account ${name} has ${2 + 3} contacts`;
const multi = `line 1
line 2`;

// Tagged template: function receives string parts and values
function upper(strings, ...values) {
  return strings.reduce((acc, s, i) => acc + s + (values[i] ? String(values[i]).toUpperCase() : ''), '');
}
upper`Hello ${name}!`; // "Hello ACME!"
```

**LWC connection:** Building URLs (`/lightning/r/Account/${id}/view`), toast messages, and dynamic CSS class strings in getters:

```javascript
get cardClass() {
  return `slds-card ${this.isActive ? 'slds-theme_success' : ''}`;
}
```

---

### Q38. What is optional chaining `?.`? — [Basic]

Short-circuits to `undefined` if the value before `?.` is `null` or `undefined`, instead of throwing.

```javascript
const owner = record?.fields?.Owner?.value?.fields?.Name?.value;
arr?.[0];             // optional element access
callback?.();         // optional call
```

**LWC connection:** Very common with `getRecord` results, `event.detail?.value`, and error objects: `error?.body?.message`.

**Caveat:** Don't overuse; `?.` can hide real bugs where something *should* exist. Cannot be used on the left side of an assignment (`a?.b = 1` is a SyntaxError).

---

### Q39. Nullish coalescing `??` vs `||`? — [Basic]

- `a || b` returns `b` if `a` is **falsy** (`0`, `''`, `false`, `NaN`, `null`, `undefined`).
- `a ?? b` returns `b` only if `a` is **null or undefined**.

```javascript
const qty = 0;
qty || 10;  // 10  - bug if 0 is valid
qty ?? 10;  // 0   - correct

'' ?? 'default'; // ''
```

Cannot mix `??` with `||`/`&&` without parentheses: `a || b ?? c` is a SyntaxError.

---

### Q40. Default parameters — any gotchas? — [Basic]

```javascript
function f(a, b = 2) { return a + b; }
f(1);            // 3
f(1, undefined); // 3   - default applies
f(1, null);      // 1   - null does NOT trigger default (1 + null = 1)

function g(a, b = a * 2) { return b; } // can reference earlier params
```

Defaults are evaluated at call time, each call (so `function f(arr = [])` gets a fresh array each time — unlike Python).

---

### Q41. Logical assignment operators — [Intermediate]

```javascript
a ||= b;  // a = a || b  (assign if a falsy)
a &&= b;  // a = a && b  (assign if a truthy)
a ??= b;  // a = a ?? b  (assign if a null/undefined)

this.cache ??= new Map();
```

They short-circuit: the assignment does not happen at all if not needed (matters for setters).

---

## H. Modules

### Q42. Named vs default exports? — [Basic]

```javascript
// utils.js
export const TAX = 0.18;
export function formatCurrency(n) { return `₹${n.toFixed(2)}`; }
export default function log(msg) { console.log(msg); }

// consumer.js
import log, { TAX, formatCurrency as fmt } from './utils';
import * as utils from './utils'; // namespace import
```

- One default export per module; any number of named exports.
- Named imports must match names (can rename with `as`).
- ES modules are: strict mode by default, singleton (evaluated once, cached), statically analyzable (imports are hoisted), and exported bindings are **live** (read-only views of the exporter's variables).

---

### Q43. How does LWC use modules? — [Intermediate]

```javascript
import { LightningElement, api, wire, track } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getAccounts from '@salesforce/apex/AccountController.getAccounts';
import ACCOUNT_NAME from '@salesforce/schema/Account.Name';
import userId from '@salesforce/user/Id';
import LABEL_SAVE from '@salesforce/label/c.Save_Label';
import { formatDate } from 'c/utils';        // your own service module
```

- Each component's main JS file **must** `export default` the component class.
- `@salesforce/apex/Class.method` imports give you a function that returns a **Promise** (or that can be wired).
- `@salesforce/schema` imports give field/object references that create **referential integrity** (Salesforce blocks deleting a field referenced this way).
- Dynamic `import()` is supported in LWC only in limited contexts (e.g., `lightning/*` lazy patterns / `lwc:component` dynamic components with a specific setting), so don't claim general dynamic imports work everywhere.

---

### Q44. How do you share utility code between LWCs? — [Intermediate]

Create a **service component**: an LWC folder with only a JS file (no HTML template) that exports functions/constants.

```javascript
// force-app/main/default/lwc/utils/utils.js
export function reduceErrors(errors) {
  if (!Array.isArray(errors)) errors = [errors];
  return errors
    .filter((e) => !!e)
    .map((e) => {
      if (Array.isArray(e.body)) return e.body.map((b) => b.message);
      if (e.body?.message) return e.body.message;
      if (typeof e.message === 'string') return e.message;
      return e.statusText;
    })
    .flat()
    .filter((m) => !!m);
}
```
```javascript
import { reduceErrors } from 'c/utils';
```

Because modules are singletons, a module-level variable in `c/utils` is shared by all importers — this can implement a simple in-memory cache or pub-sub (though use **Lightning Message Service** for cross-DOM communication).

---

## I. Arrays

### Q45. `map` vs `forEach`? — [Basic]

- `map` returns a **new array** of the same length with transformed values. Chainable.
- `forEach` returns `undefined`; used for side effects. Can't `break` (use `for...of` or `some`/`every`).

```javascript
const ids = accounts.map((a) => a.Id);
accounts.forEach((a) => console.log(a.Name));
```

**Common bug:** forgetting to return in `map` with braces: `arr.map(x => { x * 2 })` gives `[undefined, ...]`.

**Gotcha:** `forEach` does not await async callbacks:
```javascript
items.forEach(async (i) => await save(i)); // fire and forget, not sequential
for (const i of items) { await save(i); }  // sequential
await Promise.all(items.map(save));        // parallel
```

---

### Q46. `filter`, `find`, `findIndex`, `some`, `every` — [Basic]

```javascript
const opps = [
  { name: 'A', amount: 500, stage: 'Closed Won' },
  { name: 'B', amount: 5000, stage: 'Prospecting' },
];
opps.filter((o) => o.amount > 1000);        // array of all matches
opps.find((o) => o.stage === 'Closed Won'); // first match or undefined
opps.findIndex((o) => o.name === 'B');      // 1 (or -1)
opps.some((o) => o.amount > 1000);          // true - at least one, short-circuits
opps.every((o) => o.amount > 100);          // true - all, short-circuits
[].every(() => false);                      // true (vacuous truth)
[].some(() => true);                        // false
```

Also `findLast` / `findLastIndex` (ES2023).

---

### Q47. Explain `reduce` with examples. — [Intermediate]

`reduce(callback(accumulator, current, index, array), initialValue)` folds an array into a single value.

```javascript
// Sum
[1, 2, 3].reduce((sum, n) => sum + n, 0); // 6

// Group by
const byStage = opps.reduce((acc, o) => {
  (acc[o.stage] ||= []).push(o);
  return acc;
}, {});

// Array -> map by Id (super common with Salesforce records)
const byId = records.reduce((acc, r) => ({ ...acc, [r.Id]: r }), {});
// faster (no copy each iteration):
const byId2 = Object.fromEntries(records.map((r) => [r.Id, r]));

// Max
const max = nums.reduce((m, n) => (n > m ? n : m), -Infinity);
```

**Gotcha:** Without an initial value on an empty array, `reduce` throws `TypeError: Reduce of empty array with no initial value`. Always pass an initial value.

**Follow-up:** `Object.groupBy(arr, fn)` (ES2024) now does group-by natively and is supported in current evergreen browsers; mention it but show reduce too.

---

### Q48. What are the pitfalls of `sort`? — [Intermediate]

1. **Default sort is lexicographic (string) order:**
   ```javascript
   [10, 1, 5, 100].sort();          // [1, 10, 100, 5]
   [10, 1, 5, 100].sort((a, b) => a - b); // [1, 5, 10, 100]
   ```
2. **It mutates** the original array. Use `toSorted()` (ES2023) or `[...arr].sort()`.
3. Comparator must return negative / zero / positive — returning a boolean is a bug.
4. Sort is **stable** since ES2019.

```javascript
// Sort records by Name, case-insensitive, nulls last
const sorted = [...records].sort((a, b) =>
  (a.Name ?? '￿').localeCompare(b.Name ?? '￿', undefined, { sensitivity: 'base' })
);
```

**LWC connection:** `lightning-datatable` `onsort` handler: you sort `this.data` yourself and reassign a new array; sorting `@wire` data in place throws because it's read-only.

---

### Q49. `flat` and `flatMap`? — [Basic]

```javascript
[1, [2, [3, [4]]]].flat();         // [1, 2, [3, [4]]]  default depth 1
[1, [2, [3, [4]]]].flat(Infinity); // [1, 2, 3, 4]
[[1, 2], [3]].flatMap((x) => x);   // [1, 2, 3]
['a b', 'c'].flatMap((s) => s.split(' ')); // ['a','b','c']
```

`flatMap` = `map` then `flat(1)`; also useful to filter+map in one pass: return `[]` to skip.

---

### Q50. Which array methods mutate? — [Intermediate]

**Mutating:** `push`, `pop`, `shift`, `unshift`, `splice`, `sort`, `reverse`, `fill`, `copyWithin`.

**Non-mutating:** `map`, `filter`, `reduce`, `slice`, `concat`, `flat`, `flatMap`, `join`, `find`, `includes`, plus ES2023 copies: `toSorted`, `toReversed`, `toSpliced`, `with`.

```javascript
const arr = [3, 1, 2];
const s = arr.toSorted();  // arr unchanged
const w = arr.with(0, 9);  // [9,1,2], arr unchanged
```

**LWC connection:** Prefer non-mutating methods + reassignment (`this.rows = this.rows.filter(...)`) so reactivity reliably fires and you never touch read-only wire data.

---

### Q51. `includes` vs `indexOf`; `Array.from`; `Array.isArray` — [Basic]

```javascript
[NaN].includes(NaN);  // true
[NaN].indexOf(NaN);   // -1
Array.from({ length: 3 }, (_, i) => i * 2); // [0, 2, 4]
Array.from(new Set([1, 1, 2]));            // [1, 2]
Array.from(this.template.querySelectorAll('lightning-input')); // NodeList -> array
Array.isArray([]);    // true
```

---

## J. Objects, Set, Map, JSON

### Q52. `Object.keys`, `values`, `entries`, `fromEntries` — [Basic]

```javascript
const acc = { Name: 'Acme', Industry: 'Tech' };
Object.keys(acc);    // ['Name', 'Industry']
Object.values(acc);  // ['Acme', 'Tech']
Object.entries(acc); // [['Name','Acme'], ['Industry','Tech']]

// Transform an object
const upper = Object.fromEntries(
  Object.entries(acc).map(([k, v]) => [k, v.toUpperCase()])
);
```

Only **own enumerable string** keys are returned. Integer-like keys come first in ascending order, then string keys in insertion order.

**LWC connection:** Converting an Apex `Map<String, String>` (arrives as a plain object) into a combobox options array:

```javascript
this.options = Object.entries(data).map(([value, label]) => ({ label, value }));
```

---

### Q53. `Object.freeze` vs `Object.seal` vs `Object.preventExtensions` — [Intermediate]

| | Add props | Delete props | Modify values |
|---|---|---|---|
| `preventExtensions` | No | Yes | Yes |
| `seal` | No | No | Yes |
| `freeze` | No | No | No |

All are **shallow**. In strict mode (LWC), violations throw TypeError; in sloppy mode they silently fail.

```javascript
const cfg = Object.freeze({ api: { version: '62.0' } });
cfg.api.version = '63.0'; // allowed - nested not frozen
```

Deep freeze requires recursion.

---

### Q54. What does `Object.assign` do? — [Basic]

Copies own enumerable properties from sources to a target (shallow), invoking setters on the target, and returns the target.

```javascript
const merged = Object.assign({}, defaults, options);
// equivalent-ish to { ...defaults, ...options } (spread defines, doesn't invoke setters)
```

---

### Q55. What is a `Set` and when do you use it? — [Basic]

A collection of **unique** values (SameValueZero equality), insertion ordered, with O(1)-average `has`.

```javascript
const ids = new Set(['001A', '001B', '001A']);
ids.size;          // 2
ids.has('001A');   // true
ids.add('001C'); ids.delete('001B');
const unique = [...new Set(arr)];

// Objects are compared by reference
new Set([{ a: 1 }, { a: 1 }]).size; // 2
```

ES2025 added set methods: `union`, `intersection`, `difference`, `symmetricDifference`, `isSubsetOf`, etc. (available in current evergreen browsers).

**LWC connection:** Tracking selected row Ids in a datatable; checking membership in large lists. Note LWC reactivity doesn't observe internal Set/Map mutations — reassign: `this.selected = new Set(this.selected).add(id);`.

---

### Q56. `Map` vs plain object? — [Intermediate]

| | Object | Map |
|---|---|---|
| Key types | Strings & Symbols | Any value (objects, functions, numbers) |
| Order | Mostly insertion, integer keys first | Insertion order |
| Size | `Object.keys(o).length` | `map.size` |
| Iteration | via `Object.entries` | Directly iterable |
| Prototype keys risk | Yes (`constructor`, `__proto__`) | No |
| JSON serializable | Yes | No (convert via `Object.fromEntries`) |
| Frequent add/delete perf | OK | Optimized |

```javascript
const m = new Map();
m.set('001', { Name: 'Acme' });
m.get('001');
for (const [k, v] of m) { /* ... */ }
const obj = Object.fromEntries(m);
```

**LWC connection:** Apex `Map<Id, Account>` returns to JS as a **plain object**, not a `Map`. And you cannot pass a JS `Map` to Apex directly — serialize as a plain object.

---

### Q57. What are `WeakMap` and `WeakSet`? — [Advanced]

- Keys must be objects (or non-registered symbols).
- Hold keys **weakly** — if no other reference exists, the entry can be garbage collected.
- Not iterable, no `size`.

Use case: attaching private metadata/caches to objects (e.g., DOM nodes) without preventing GC.

```javascript
const cache = new WeakMap();
function compute(obj) {
  if (!cache.has(obj)) cache.set(obj, expensive(obj));
  return cache.get(obj);
}
```

---

### Q58. `JSON.stringify` / `JSON.parse` gotchas? — [Intermediate]

```javascript
JSON.stringify({ a: undefined, b: () => 1, c: Symbol() }); // '{}'
JSON.stringify([undefined, () => 1]);  // '[null,null]'
JSON.stringify({ d: new Date(0) });    // '{"d":"1970-01-01T00:00:00.000Z"}'
JSON.stringify({ n: NaN });            // '{"n":null}'
JSON.stringify(10n);                   // TypeError: BigInt
// circular -> TypeError

JSON.stringify(obj, null, 2);          // pretty print
JSON.stringify(obj, ['Id', 'Name']);   // whitelist keys
JSON.parse('{"d":"2026-10-12"}', (k, v) => (k === 'd' ? new Date(v) : v)); // reviver
```

Objects can define `toJSON()` to control serialization.

**LWC connection:**
- Debugging proxies: `console.log(this.records)` shows a Proxy; use `console.log(JSON.stringify(this.records))` or `JSON.parse(JSON.stringify(...))` to see plain data.
- Passing complex data to Apex: you can pass objects directly as parameters (they map to Apex types/wrapper classes), or stringify and `JSON.deserialize` in Apex.

---

### Q59. `for...in` vs `for...of`? — [Basic]

- `for...in` iterates **enumerable property keys** (strings), including inherited enumerable ones. Meant for objects.
- `for...of` iterates **values** of an **iterable** (Array, String, Map, Set, NodeList). Plain objects are not iterable.

```javascript
const arr = ['a', 'b'];
for (const i in arr) console.log(i);  // '0', '1' (strings)
for (const v of arr) console.log(v);  // 'a', 'b'
for (const v of { a: 1 }) {}          // TypeError: not iterable
for (const [k, v] of Object.entries({ a: 1 })) {}  // ok
```

Avoid `for...in` on arrays.

---

### Q60. What is a `Symbol`? — [Advanced]

A unique, immutable primitive often used as a non-colliding property key.

```javascript
const id = Symbol('id');
const o = { [id]: 123 };
Object.keys(o);          // [] - symbols are not enumerated by keys/JSON
Symbol('x') === Symbol('x'); // false
Symbol.for('x') === Symbol.for('x'); // true (global registry)
```

Well-known symbols customize language behavior: `Symbol.iterator` (make an object iterable), `Symbol.toPrimitive`, `Symbol.asyncIterator`.

```javascript
const range = {
  from: 1, to: 3,
  *[Symbol.iterator]() { for (let i = this.from; i <= this.to; i++) yield i; },
};
[...range]; // [1, 2, 3]
```

---

## Quick Revision Cheat Sheet

- `const` by default, `let` when reassigning, never `var`.
- TDZ: `let/const/class` hoisted but uninitialized.
- Closures capture variables, not values. `let` in loops = fresh binding per iteration.
- `this`: new > explicit > implicit > default. Arrows are lexical. LWC template handlers are bound to the component; your own callbacks are not.
- `===` always. Remember the 8 falsy values; `[]` and `{}` are truthy.
- Spread is shallow. `@wire` data is read-only: copy then modify.
- `??` for defaults when 0/'' are valid; `?.` for safe deep access.
- `sort()` without comparator sorts as strings and mutates.
- Apex Maps arrive as plain objects. Reassign arrays/objects to trigger reactivity reliably.
