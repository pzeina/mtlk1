# Epistemic LTL Model Checking in LTSmin: Technical Documentation

**Subject**: Implementation of the knowledge operator K_i(φ) as a semantically correct,
on-the-fly Büchi automaton in the LTSmin PINS framework.

**Status**: Implemented, tested.

---

## Table of Contents

1. [Motivation and Problem Statement](#1-motivation-and-problem-statement)
2. [Background: LTL Model Checking in LTSmin](#2-background-ltl-model-checking-in-ltsmin)
3. [The Knowledge Operator and Its Semantics](#3-the-knowledge-operator-and-its-semantics)
4. [Prior State: What Was Wrong](#4-prior-state-what-was-wrong)
5. [Companion Büchi Automaton Approach](#5-companion-büchi-automaton-approach)
6. [Enriched Belief States](#6-enriched-belief-states)
7. [ltl2ba Sequential Reset Fix](#7-ltl2ba-sequential-reset-fix)
8. [Code Architecture: Modified Files](#8-code-architecture-modified-files)
9. [Detailed Implementation](#9-detailed-implementation)
   - 9.1 [ltl2ba reset (ltl2ba/mem.c, lex.c, ltl2ba.h, util.c)](#91-ltl2ba-reset)
   - 9.2 [knowledge.h – API Extension](#92-knowledgeh--api-extension)
   - 9.3 [knowledge.c – Enriched Belief Updates](#93-knowledgec--enriched-belief-updates)
   - 9.4 [pins2pins-ltlk.c – Companion BA Construction and Evaluation](#94-pins2pins-ltlkc--companion-ba-construction-and-evaluation)
10. [Product State Structure](#10-product-state-structure)
11. [Algorithm: Belief Update with Companion Automata](#11-algorithm-belief-update-with-companion-automata)
12. [Algorithm: Evaluating K_i(φ) at Model-Checking Time](#12-algorithm-evaluating-k_iφ-at-model-checking-time)
13. [Dead-Sentinel: Persistent Rejection](#13-dead-sentinel-persistent-rejection)
14. [Correctness Argument](#14-correctness-argument)
15. [Limitations and Known Constraints](#15-limitations-and-known-constraints)
16. [Testing](#16-testing)
17. [Usage](#17-usage)
18. [Inspiration: MCMAS](#18-inspiration-mcmas)

---

## 1. Motivation and Problem Statement

The goal is to allow LTLK model-checking queries of the form:

```
<> K0(G p)
[] (p -> <> K0(p))
K0(p U q)
```

where `K_i(φ)` means "agent i **knows** that φ holds", and φ can be an
arbitrary LTL formula over model propositions.

The standard S5 semantics of the K operator is:

> `K_i(φ)` is **true** at a system state s iff φ holds on **every path starting
> from every state** s' that agent i considers possible (its *belief set* B_i(s)).

When φ contains temporal operators (G, F, X, U, R, …), this is not a
propositional check — it asks whether φ is satisfied along future *paths*, not
just at point states.

---

## 2. Background: LTL Model Checking in LTSmin

LTSmin performs LTL model checking through the **automata-theoretic approach**:

1. Negate the formula: ψ = ¬φ.
2. Convert ψ to a Büchi automaton (BA) using **ltl2ba** (Gastin-Oddoux algorithm).
3. Compute the product of the model (as a PINS automaton) with the BA.
4. Search for an accepting cycle in the product (SCC decomposition).

The PINS layer `pins2pins-ltlk` wraps any PINS model to add:
- a **Büchi state** component to each product state,
- a **belief set** component for each agent.

The product automaton's accepting condition is: the BA component is in an
accepting state. Any accepting cycle found witnesses a counterexample (a run
satisfying ¬φ, i.e., violating φ).

---

## 3. The Knowledge Operator and Its Semantics

Under **synchronous perfect recall** semantics (Fagin et al., 1995):

- Agents observe a subset of state variables (given by an observability mask).
- Each agent maintains a **belief set**: the set of all states consistent with
  what it has observed so far.
- `K_i(φ)` holds at time t iff φ holds on **every path** through every state in
  the current belief set of agent i.

Formally, let B_i(t) be the belief set of agent i at step t. Then:

$$K_i(\varphi) @ t \iff \forall s \in B_i(t): (M, s) \models \varphi$$

The critical point: when φ is a temporal formula, the right-hand side is not a
single-state predicate. It refers to entire run segments starting from each
belief state. This **cannot** be reduced to a per-state boolean.

---


## 4. Companion Büchi Automaton Approach

The implementation is inspired by MCMAS (Multi-agent model checker, Lomuscio et al.) and
the classic product-automaton method extended to epistemic logics.

**Key idea**: For each `K_i(φ_j)` atom in the *outer* Büchi automaton (the BA
built from ¬φ_outer), build a *companion* Büchi automaton BA_j for φ_j
(the LTL formula inside K). Then:

- Every state stored in agent i's **belief set** is *enriched* with the current
  state of every companion BA.
- A belief update simultaneously:
  1. advances the model state (standard synchronous-perfect-recall filtering),
  2. advances each companion BA state by one step on the new model state.
- `K_i(φ_j)` is **true** iff every enriched belief state has companion BA_j in an
  **accepting** state.

This is the theoretically correct reduction: K_i(φ) is true iff φ accepted
on every path starting from every belief state — tracked incrementally via the
Büchi automaton.

---

## 6. Enriched Belief States

A **plain** belief set stores elements of the form:

```
[model_state[0], ..., model_state[model_len-1]]
```

An **enriched** belief set stores elements of the form:

```
[model_state[0], ..., model_state[model_len-1],
 ba_q[0], ba_q[1], ..., ba_q[num_k_atoms-1]]
```

where `ba_q[j]` is the current state index in companion BA_j for that particular
history through the belief set. Different entries in the same belief set can
have different `ba_q` values, reflecting that different possible worlds have
followed different execution paths and thus advanced the companion automaton
to different states.

The total *state_length* stored in the `knowledge_mgr` is:

```c
state_length = model_len + num_k_atoms
```

The observability comparison (`same_observation`) checks only the first
`model_len` components — the BA state slots are never observable.

---

## 7. ltl2ba Sequential Reset Fix

The companion automaton approach requires calling **ltl2ba multiple times** in
sequence within the same process:

1. First call: build the outer BA for ¬φ_outer.
2. Subsequent calls: build BA_j for each φ_j (one per K-atom).

The original ltl2ba code used **global state** that was never cleaned up between
calls:

- `freelist[80]` / `req[80]` / `event[3][80]` in `mem.c` — slab allocator
  free lists and counters.
- `atrans_list`, `gtrans_list`, `btrans_list` — recycled transition object lists
  pointing into already-freed memory.
- `symtab[256]` in `lex.c` — symbol hash table retaining symbols from the
  previous formula, causing name collisions.

**Fix**: Two new functions, called from `ltl2ba_init()`:

```c
// ltl2ba/mem.c
void ltl2ba_reset_mem(void) {
    memset(freelist, 0, sizeof(freelist));
    memset(req,      0, sizeof(req));
    memset(event,    0, sizeof(event));
    atrans_list = gtrans_list = btrans_list = NULL;
    aallocs = afrees = apool =
    gallocs = gfrees = gpool =
    ballocs = bfrees = bpool = 0;
}

// ltl2ba/lex.c
void ltl2ba_reset_lex(void) { memset(symtab, 0, sizeof(symtab)); }
```

Both are declared in `ltl2ba/ltl2ba.h` and called at the top of `ltl2ba_init()`
in `ltl2ba/util.c`. After this fix, sequential in-process ltl2ba calls are safe
without any forking.

---

## 8. Code Architecture: Modified Files

| File | Change |
|------|--------|
| `ltl2ba/mem.c` | Added `ltl2ba_reset_mem()` after static variable declarations |
| `ltl2ba/lex.c` | Added `ltl2ba_reset_lex()` + `#include <string.h>` |
| `ltl2ba/ltl2ba.h` | Declared `ltl2ba_reset_mem()` and `ltl2ba_reset_lex()` |
| `ltl2ba/util.c` | Called both reset functions at start of `ltl2ba_init()` |
| `src/pins-lib/knowledge.h` | Added `k_atom_companion_t` type; extended `knowledge_create()` signature; added `knowledge_register_initial_state()`, `knowledge_k_atom_holds()` |
| `src/pins-lib/knowledge.c` | Added enriched state logic: `expand_ba_states()`, enriched `knowledge_update_cb()`, `knowledge_k_atom_holds()`, extended `knowledge_create()`, `knowledge_register_initial_state()` |
| `src/pins-lib/pins2pins-ltlk.c` | Added `k_atoms` field to `ltlk_context_t`; added `init_companion_ba()`, `build_k_atom_companions()`, `find_k_atom_pred_idx()`, `has_temporal_operator()`; updated `eval_ltlk_expr()` LTLK_KNOWS case; wired companion BAs in `GBaddLTLK()` |
| `src/tests/test-ltlk-parser.c` | Added regression tests: `K0(<> true)`, `K0([] true)`, `K0(true U true)`, `<> K0([] true)` |

---

## 9. Detailed Implementation

### 9.1 ltl2ba Reset

**`ltl2ba/mem.c`**

```c
// Placed AFTER the static declarations of freelist[], req[], event[][]:
void ltl2ba_reset_mem(void) {
    memset(freelist, 0, sizeof(freelist));   // slab allocator free lists
    memset(req,      0, sizeof(req));         // block-size requests
    memset(event,    0, sizeof(event));       // allocation event counters
    atrans_list = gtrans_list = btrans_list = NULL;  // recycled trans objects
    aallocs = afrees = apool =
    gallocs = gfrees = gpool =
    ballocs = bfrees = bpool = 0;
}
```

**`ltl2ba/lex.c`**

```c
void ltl2ba_reset_lex(void) { memset(symtab, 0, sizeof(symtab)); }
```

**`ltl2ba/util.c`** — inside `ltl2ba_init()`:

```c
ltl2ba_reset_mem();   // discard tl_emalloc freelist
ltl2ba_reset_lex();   // clear stale symbol table entries
```

---

### 9.2 knowledge.h – API Extension

**New type `k_atom_companion_t`**:

```c
typedef struct k_atom_companion {
    struct ltsmin_buchi      *ba;   // companion BA for phi_j; NULL => propositional
    struct ltsmin_parse_env_s *env; // parse environment for BA predicate evaluation
} k_atom_companion_t;
```

**Extended `knowledge_create()` signature**:

```c
knowledge_mgr_t *knowledge_create(
    model_t               parent_model,
    int                   model_len,        // length of model state vector
    int                   num_agents,
    const bitvector_t    *observable_vars,  // per-agent observability mask
    int                   num_k_atoms,      // = outer BA predicate count
    const k_atom_companion_t *k_atoms       // NULL if num_k_atoms == 0
);
```

**New functions**:

```c
// Register initial state, padding BA slots with 0 (BA start state).
int knowledge_register_initial_state(knowledge_mgr_t *km,
                                      const int *model_state);

// Evaluate K_i(phi_j) via companion BA acceptance.
// Returns 1 (holds), 0 (does not hold), or -1 (no companion BA / fallback).
int knowledge_k_atom_holds(const knowledge_mgr_t *km,
                            int belief_id, int k_atom_idx);
```

---

### 9.3 knowledge.c – Enriched Belief Updates

**Internal struct extension**:

```c
struct knowledge_mgr {
    // ...existing fields...
    int                     model_len;     // original model state vector length
    int                     state_length;  // model_len + num_k_atoms
    int                     num_k_atoms;
    const k_atom_companion_t *k_atoms;
};
```

**`knowledge_create()`** sets:

```c
km->state_length = model_len + num_k_atoms;
```

**`same_observation()`** only compares the first `model_len` entries:

```c
for (int i = 0; i < km->model_len; i++) {
    if (bitvector_is_set(obs, i) && lhs[i] != rhs[i]) return false;
}
```

**`expand_ba_states()`** — the core new function:

```c
static void expand_ba_states(update_cb_ctx_t *ctx, int *enriched, int k_idx)
```

Called recursively for `k_idx` in `[0, num_k_atoms)`. For each companion BA_j
(at index `k_idx`):

1. If `atom->ba == NULL` (propositional K-atom): write `0` as placeholder and
   recurse to next k-atom.
2. If `old_q == ba->state_count` (dead sentinel): keep sentinel permanently, recurse.
3. Otherwise: evaluate BA_j's predicates on the *model* component of `enriched`,
   find all valid BA transitions from `old_q`, and recurse for each target state.
4. If **no** valid transition exists: write the dead sentinel (`ba->state_count`)
   and recurse — the belief state is permanently marked as rejected.

When `k_idx == num_k_atoms`, call `belief_add_enriched()` to register the
completed enriched state in the new belief set.

**`knowledge_update_cb()`** — called by `GBgetTransitionsAll` for each successor:

```c
if (km->num_k_atoms == 0) {
    belief_add_enriched(ctx, dst);           // legacy path (no companion BAs)
} else {
    int enriched[km->state_length];
    memcpy(enriched, dst, sizeof(int) * km->model_len);
    expand_ba_states(ctx, enriched, 0);      // enriched path
}
```

**`knowledge_k_atom_holds()`**:

```c
for each enriched belief state e:
    int q = e[model_len + k_atom_idx];
    if (q < 0 || q >= ba->state_count): return 0;   // dead sentinel or invalid
    if (!ba->states[q]->accept):        return 0;   // non-accepting BA state
return 1;  // all belief states are in accepting BA states
```

---

### 9.4 pins2pins-ltlk.c – Companion BA Construction and Evaluation

**New fields in `ltlk_context_t`**:

```c
k_atom_companion_t *k_atoms;        // array[ba->predicate_count]
int                 k_atoms_count;  // = ba->predicate_count
```

**`init_companion_ba(phi)`** — builds BA for a single subformula:

```c
static ltsmin_buchi_t *init_companion_ba(ltsmin_expr_t phi) {
    ltsmin_ltl2ba(phi);      // phi is NOT negated (companion tracks acceptance)
    return ltsmin_buchi();
}
```

Note: the outer BA is built from `¬φ_outer` (standard counterexample search),
but companion BAs are built from `φ_j` directly (we want to check that φ_j *is*
accepted, not find a counterexample to it).

**`build_k_atom_companions()`** — iterates outer BA predicates:

```c
for each predicate[i] in outer_ba:
    if predicate[i]->token != LTLK_KNOWS:
        companions[i] = {NULL, NULL};   // propositional predicate
    else:
        phi = predicate[i]->arg1;       // the subformula inside K_i(…)
        comp = init_companion_ba(phi);
        if comp != NULL:
            set_pins_semantics for comp->predicates
            companions[i] = {comp, env};
        else:
            companions[i] = {NULL, NULL};   // empty BA (trivial formula)
```

Called **after** the outer BA is built so that `ba->predicates[]` is already
populated.

**`find_k_atom_pred_idx(ba, k_expr)`** — looks up the predicate index for a
given `K_i(φ_j)` expression node using `LTSminExprEq` for structural equality.

**`eval_ltlk_expr()` LTLK_KNOWS case**:

```c
case LTLK_KNOWS: {
    int aid = resolve_agent(ctx, expr);
    int bid = knowledge_ids[aid];

    if (ctx->k_atoms != NULL) {
        int pred_idx = find_k_atom_pred_idx(ctx->ba, expr);
        if (pred_idx >= 0) {
            if (ctx->k_atoms[pred_idx].ba != NULL)
                // Temporal phi: delegate entirely to companion BA acceptance
                return knowledge_k_atom_holds(ctx->knowledge, bid, pred_idx);
            if (has_temporal_operator(expr->arg1))
                // Temporal phi with empty companion BA: by semantics, false
                return 0;
        }
    }
    // Propositional phi: classic forall check over current belief set
    k_eval_ctx_t ec = { ctx, expr->arg1, knowledge_ids };
    return knowledge_forall(ctx->knowledge, bid, k_eval_cb, &ec);
}
```

**`has_temporal_operator(e)`** — traverses the expression tree to detect G, F,
X, U, R, W, M operators. Used to distinguish propositional from temporal
subformulas when the companion BA is NULL (ltl2ba produced no automaton).

**`GBaddLTLK()` wiring** (in order):

```c
// 1. Build outer BA (standard, from ¬formula)
ctx->ba = init_ltlk_buchi(model, ltlk_expr, env);

// 2. Build companion BAs for all K-atoms in outer BA
ctx->k_atoms       = build_k_atom_companions(model, ctx->ba, env);
ctx->k_atoms_count = ctx->ba->predicate_count;

// 3. Create knowledge manager with companion BA metadata
ctx->knowledge = knowledge_create(model, ctx->old_len, ctx->num_agents,
                                  ctx->observable_vars,
                                  ctx->k_atoms_count, ctx->k_atoms);

// 4. Register ENRICHED initial state (model + BA start states = 0)
int init_sid = knowledge_register_initial_state(ctx->knowledge, init + 1);
```

---

## 10. Product State Structure

The final product state vector has length `1 + model_len + num_agents`:

```
[ltlk_buchi | model_state[0..model_len-1] | belief_id[0..num_agents-1]]
```

- `ltlk_buchi` (index 0): current state in the outer Büchi automaton (built
  from ¬formula).
- `model_state`: the original model's state vector.
- `belief_id[a]`: an integer ID (pointer into the belief-set hash table) for
  the belief set of agent a.

The belief table itself stores **enriched** entries of length
`model_len + num_k_atoms`.

---

## 11. Algorithm: Belief Update with Companion Automata

On each product transition `(s, ba_q, B_0, …, B_{n-1}) → (s', ba_q', B'_0, …)`:

**For each agent a:**

```
B'_a = {}
for each enriched_state e in B_a:
    for each successor e_model → dst_model in the underlying system:
        if obs_a(dst_model) == obs_a(s'):
            for each combination of BA advances (expand_ba_states):
                enriched_dst = [dst_model | ba_q'_0 | ... | ba_q'_{k-1}]
                B'_a = B'_a ∪ {intern(enriched_dst)}
```

The `expand_ba_states` recursion handles each companion BA k:

```
given: enriched[model_len + k] = old_q_k
- evaluate BA_k predicates on dst_model
- find matching transitions from old_q_k
- if none: set enriched[model_len + k] = ba_k->state_count  (dead sentinel)
- if one or more: set enriched[model_len + k] = target_q  (for each target)
- recurse for k+1
```

The belief set is hash-consed: identical enriched states map to the same ID,
so the belief set is a compact bitset over state IDs.

---

## 12. Algorithm: Evaluating K_i(φ) at Model-Checking Time

At each product state reachable by the SCC search, the outer Büchi automaton's
predicate vector is evaluated. When a predicate `K_i(φ_j)` is reached:

**Case 1: φ_j is a temporal formula and companion BA_j was built:**

```
K_i(φ_j) = 1  iff  ∀ enriched_state e ∈ B_i: ba_j.states[e[model_len+j]].accept
```

The companion BA has been tracking the history of every belief state from the
very beginning. Its acceptance states encode exactly "the path ending here has
satisfied φ_j".

**Case 2: φ_j is propositional (no companion BA):**

```
K_i(φ_j) = 1  iff  ∀ e ∈ B_i: φ_j(e[0..model_len-1])
```

Evaluated directly by `knowledge_forall` with `k_eval_cb`.

**Case 3: φ_j is temporal but companion BA is NULL (ltl2ba yielded empty BA):**

```
K_i(φ_j) = 0  (always)
```

An empty BA (produced when ltl2ba recognizes the formula is universally
unsatisfiable, e.g. `<> false`) means no path can satisfy φ_j, so K_i(φ_j)
is false everywhere.

---

## 13. Dead-Sentinel: Persistent Rejection

The dead sentinel `ba_j->state_count` is an index one beyond the valid range
`[0, state_count-1]`. It serves as a permanent "rejected" marker.

When a model path visiting a belief state violates the companion automaton (no
valid transition exists for the current predicates), that belief state is
**not dropped** from the belief set — instead its BA slot is set to the
sentinel. This is critical for correctness:

- The belief set represents all worlds the agent *considers possible*.
- Even if φ_j is violated in one possible world, the agent still considers that
  world possible.
- Therefore K_i(φ_j) must remain false as long as any such world is in the
  belief set.

Once a belief state reaches the sentinel:

```c
if (old_q == atom->ba->state_count) {
    enriched[km->model_len + k_idx] = atom->ba->state_count;  // stay dead
    expand_ba_states(ctx, enriched, k_idx + 1);
    return;
}
```

It is kept with the sentinel through **all future belief updates**, ensuring
`knowledge_k_atom_holds()` returns 0 for that belief set as long as that state
remains in it.

---

## 14. Correctness Argument

**Theorem (informal)**: The model checker accepts an LTLK formula φ (i.e.,
finds no counterexample) iff every run of the model satisfies φ under
synchronous-perfect-recall semantics.

**Sketch**:

1. The outer BA encodes ¬φ. An accepting run in the product witnesses a
   violation of φ.
2. The product state includes `(ltlk_q, model_state, belief_ids)`.
3. `K_i(ψ)` is a predicate evaluated at each step; its truth value gates outer
   BA transitions.
4. For temporal ψ: companion BA_ψ tracks whether the history of each possible
   world (belief state) has satisfied ψ. Since BA_ψ is the standard Büchi
   acceptance automaton for ψ, BA_ψ is in an accepting state at step t iff the
   prefix seen so far can be extended to a full accepting run for ψ, which
   (for Büchi) means ψ is satisfied.
5. The dead-sentinel prevents premature recovery: once a belief state's history
   falsifies ψ, it is permanently marked non-accepting.
6. Therefore `knowledge_k_atom_holds()` returns 1 at step t iff **every**
   possible history through the belief set satisfies ψ, which matches the S5
   semantics.

**Caveats**:
- The current implementation handles single-step belief update (synchronous
  perfect recall). Other epistemic semantics (asynchronous, bounded recall)
  are not yet supported.
- Only the K_i (individual knowledge) operator is supported; common knowledge
  and distributed knowledge operators are not yet handled.
- The companion BA approach is exact for LTL (ω-regular) formulas. It is not
  exact for full CTL* or epistemic μ-calculus.

---

## 15. Limitations and Known Constraints

| Constraint | Details |
|-----------|---------|
| Max 30 outer BA predicates | Hard limit (bitmask using `int`). Enforced at runtime: `Abort("More than 30 predicates")`. |
| Synchronous perfect recall only | `--ltlk-semantics sync-perfect-recall` is the only implemented mode. |
| Single K operator | Only `K_i` (individual knowledge) is implemented. Common knowledge `CK`, distributed knowledge `D`, etc. are not. |
| Determinism of companion BA | Non-deterministic Büchi automata are handled by `expand_ba_states()` branching, but this can cause exponential belief-state splits in extreme cases. |
| `--grey` / `--cached` not supported | `ltlk_spin_long()` and `ltlk_spin_short()` abort with an error. Only `ltlk_spin_all()` is implemented. |

---

## 16. Testing

### Unit Tests (src/tests/test-ltlk-parser.c)

The `test-ltlk-parser` binary verifies that the outer Büchi automaton for each
formula contains the expected number of K-atom predicates:

```c
check_formula("K0(true)",           1);  // propositional K-atom
check_formula("<> K0(true)",        1);  // temporal outer, propositional K
check_formula("K0(<> true)",        1);  // temporal inner (G-like, trivially true)
check_formula("K0([] true)",        1);  // G true: all paths accept
check_formula("K0(true U true)",    1);  // Until: trivially accepting
check_formula("<> K0([] true)",     1);  // temporal outer + temporal inner
check_formula("<> (K0(true) && K1(true))", 2);  // two agents
check_reproducibility();                 // 100 × stability check
check_scalability();                     // 8 agents
```

Run with:

```bash
make -C src/tests test-ltlk-parser && src/tests/test-ltlk-parser
```

### End-to-End Tests (dve2lts-seq)

```bash
# K0(true): trivially satisfied → empty product, exit 0
src/pins2lts-seq/dve2lts-seq --ltlk-agents 1 --ltlk 'K0(true)' examples/simple_ltlk.dve

# <> K0(true): liveness → no counterexample found, exit 0
src/pins2lts-seq/dve2lts-seq --ltlk-agents 1 --ltlk '<> K0(true)' examples/simple_ltlk.dve

# K0(<> false): semantically unsatisfiable → accepting cycle found, exit 1
src/pins2lts-seq/dve2lts-seq --ltlk-agents 1 --ltlk 'K0(<> false)' examples/simple_ltlk.dve
```

Expected exit codes:
- `0` = no property violation (formula holds or product empty)
- `1` = accepting cycle found (formula violated / formula is a tautological falsity)

---

## 17. Usage

### Command Line

```bash
dve2lts-seq \
    --ltlk-agents <N>              \   # number of agents (N >= 1)
    --ltlk '<formula>'             \   # LTLK formula or path to .ltlk file
    --ltlk-semantics sync-perfect-recall \
    [model.dve]
```

### Formula Syntax

```
phi ::= true | false
      | <state-proposition>      -- atomic proposition defined in the model
      | phi && phi               -- conjunction
      | phi || phi               -- disjunction
      | !phi                     -- negation
      | phi -> phi               -- implication
      | phi <-> phi              -- equivalence
      | [] phi                   -- globally (G)
      | <> phi                   -- eventually (F)
      | X phi                    -- next (X)
      | phi U phi                -- until (U)
      | phi R phi                -- release (R)
      | K_i(phi)                 -- agent i knows phi  (i = 0, 1, ...)
```

Note: `K_i` is written as `K0`, `K1`, etc.

### Observability Configuration

By default all state variables are observable by all agents. To customize, call
`GBsetLTLKObservability()` before `GBaddLTLK()` with an `ltlk_obs_config_t`
specifying per-agent `bitvector_t` observability masks.

---

## 18. Inspiration: MCMAS

This implementation was directly inspired by **MCMAS** (Model Checker for
Multi-Agent Systems, Lomuscio et al., Imperial College London). MCMAS implements
epistemic model checking for LTL·K by:

- Building OBDDs of the reachable state space with belief sets encoded
  symbolically.
- Evaluating K_i(φ) via alternating-time temporal logic or LTL product
  construction.

Our approach differs in that it is:
- **Explicit-state** (not symbolic/OBDD), following LTSmin's PINS architecture.
- **On-the-fly** (no pre-built full state space), integrated directly into the
  Büchi product search.
- Using **companion Büchi automata** per K-atom rather than a single global
  alternating automaton.

This makes it suitable for large models where BDD explosion is a concern, at
the cost of potentially larger explicit belief sets.

---

## Appendix A: File Summary with Line Counts

| File | Total Lines | Lines Changed |
|------|------------|---------------|
| `ltl2ba/mem.c` | 267 | ~30 (reset + include) |
| `ltl2ba/lex.c` | ~80 | ~5 |
| `ltl2ba/ltl2ba.h` | ~50 | 2 |
| `ltl2ba/util.c` | ~60 | 2 |
| `src/pins-lib/knowledge.h` | 138 | 60 (new API) |
| `src/pins-lib/knowledge.c` | 600 | ~200 (enriched state machinery) |
| `src/pins-lib/pins2pins-ltlk.c` | 848 | ~120 (companion BA + eval rewrite) |
| `src/tests/test-ltlk-parser.c` | 125 | 4 (new formula cases) |

---

## Appendix B: Glossary

| Term | Definition |
|------|-----------|
| **BA** | Büchi automaton |
| **Companion BA** | A separate Büchi automaton built for the LTL subformula φ_j inside each K_i(φ_j) K-atom |
| **Dead sentinel** | The value `ba->state_count` used as a permanent "rejected" marker in enriched belief states |
| **Enriched state** | A belief-set entry of the form `[model_state | ba_q_0 | ... | ba_q_{k-1}]` |
| **Belief set** | The set of all system states agent i considers possible at a given moment |
| **K-atom** | A `K_i(φ_j)` subexpression appearing as an atomic predicate in the outer BA |
| **Outer BA** | The Büchi automaton built from ¬φ_outer, used for the main product construction |
| **PINS** | Partitioned Interface for the Next State — LTSmin's model interface abstraction |
| **Synchronous perfect recall** | Epistemic semantics where all agents observe transitions simultaneously and remember the full history |
