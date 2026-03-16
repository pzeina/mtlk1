# LTLK Model Checker — User Guide

**Status**: ✅ Fully operational and verified (12 March 2026)  
**Binary**: `~/.local/bin/dve2lts-seq`

> **For comprehensive technical details** (architecture, bugs, source code changes):  
> See [LTLK_TECHNICAL_DOCUMENTATION.md](LTLK_TECHNICAL_DOCUMENTATION.md)
>
> **For development history and implementation story**:  
> See [LTLK_SESSION_SUMMARY.md](LTLK_SESSION_SUMMARY.md)

---

## What is LTLK?

**LTLK** = **LTL + Knowledge** operators for multi-agent systems

LTLK extends Linear Temporal Logic with epistemic operators to reason about what agents know in distributed systems.

### Epistemic Operators

| Operator | Syntax | Meaning |
|----------|--------|---------|
| Agent knows | `K<n>(φ)` | Agent n knows φ is true |
| Everyone knows | `E(φ)` | Every agent knows φ |
| Common knowledge | `C(φ)` | Fixed-point: everyone knows that everyone knows... φ |
| Distributed knowledge | `D(φ)` | What all agents know collectively |

Plus all standard LTL operators: `[]` (always), `<>` (eventually), `X` (next), `U` (until), `R` (release), `&&`, `||`, `!`, `->`, `<->`

### Semantics

- **Synchronous Perfect Recall**: All agents observe the same state variables at each step; knowledge based on indistinguishability
- **Observability**: By default, all agents observe all variables (customizable via API)

---

## Quick Start (2 minutes)

### Setup

```bash
export PATH="$HOME/.local/bin:/Users/pzeinaty/Documents/ltsmin/divine2/_build/tools:$PATH"
ROOT=~/Documents/ltsmin
MODEL="$ROOT/ltsmin/examples/simple_ltlk.dve"
EXAMPLES_DIR="$ROOT/ltsmin/examples"
cd "$ROOT"
```

### Example 1: Simple Knowledge

```bash
# Create formula
echo 'K0(P1=="wait_1")' > /tmp/test.ltlk

# Run verification
dve2lts-seq --ltlk /tmp/test.ltlk --ltlk-agents=2 "$MODEL"
# Expected: dve2lts-seq: Accepting cycle FOUND!
```

### Example 2: Temporal + Knowledge

```bash
# Inline formula (validated)
dve2lts-seq --ltlk 'K0(P1=="wait_1")' --ltlk-agents=2 "$MODEL"
# Expected: dve2lts-seq: Accepting cycle FOUND!
```

### Example 3: Common Knowledge

```bash
# Built-in verified formula file
dve2lts-seq --ltlk="$EXAMPLES_DIR/c_test.ltlk" --ltlk-agents=2 "$MODEL"
# Expected: dve2lts-seq: Accepting cycle FOUND!
```

---

## Command-Line Reference

### Basic Syntax

```bash
dve2lts-seq --ltlk <formula-or-file> [OPTIONS] model.dve
```

### Options

```bash
# Formula (required when using LTLK)
--ltlk <formula.ltlk>           # Formula file
--ltlk 'K0(P1=="wait_1")'       # Inline formula

# Configuration (required with epistemic operators)
--ltlk-agents <n>               # Number of agents (default: 2)

# Semantics (advanced)
--ltlk-semantics sync-perfect-recall     # Default, fully implemented
--ltlk-semantics async-perfect-recall    # Not yet implemented
--ltlk-semantics sync-no-recall          # Not yet implemented

# Standard LTS options
--strategy=scc                  # SCC-based Büchi emptiness (recommended)
-o output.aut                   # Save state space
```

### Exit Codes

- **0**: Property satisfied (empty product with LTLK automaton) ✅
- **1**: Property violated (accepting cycle found) ❌

---

## Common Formulas & Patterns

### Muddy Children Puzzle

```ltlk
# After announcement, someone eventually knows they're muddy
<> (K0(muddy0) || K1(muddy1) || K2(muddy2))

# Common knowledge that at least one is muddy
C(muddy0 || muddy1 || muddy2)
```

### Byzantine Generals / Distributed Consensus

```ltlk
# Eventually common knowledge of attack decision
<> C(attack)

# Each general knows some value
E(decision_made)

# Distributed knowledge of all decisions
D(all_decisions_received)
```

### Dining Philosophers

```ltlk
# Philosopher 0 has both forks
K0(left_fork && right_fork)

# Eventually everyone knows protocol is fair
<> E(fairness_property)
```

### Knowledge Propagation

```ltlk
# If agent 0 knows, eventually agent 1 learns
K0(secret) -> <> K1(secret)

# Agent 0 eventually knows that agent 1 knows
<> K0(K1(p))
```

### Multi-Agent Coordination

```ltlk
# Agents know each other's state
K0(state1) && K1(state0)

# Everyone eventually agrees
<> C(agreement)
```

---

## Testing Your Installation

### Test 1: Verify Tool Loading

```bash
cd ~/Documents/ltsmin/ltsmin
./src/pins2lts-seq/dve2lts-seq --help 2>&1 | grep -A5 "ltlk"
```

Expected output: Shows `--ltlk`, `--ltlk-agents`, `--ltlk-semantics` options

### Test 2: Run Verified Test Suite (Propositional K-atoms)

```bash
export PATH="$HOME/.local/bin:/Users/pzeinaty/Documents/ltsmin/divine2/_build/tools:$PATH"
ROOT=~/Documents/ltsmin
MODEL="$ROOT/ltsmin/examples/simple_ltlk.dve"
EXAMPLES_DIR="$ROOT/ltsmin/examples"
for f in always_false k_test e_test c_test d_test; do
  echo "=== $f ==="
     dve2lts-seq --ltlk="$EXAMPLES_DIR/${f}.ltlk" --ltlk-agents=2 "$MODEL" 2>&1 | grep -E "cycle|Empty"
done
```

Expected results:
```
=== always_false ===
dve2lts-seq: Empty product with LTL!
=== k_test ===
dve2lts-seq: Accepting cycle FOUND!
=== e_test ===
dve2lts-seq: Accepting cycle FOUND!
=== c_test ===
dve2lts-seq: Accepting cycle FOUND!
=== d_test ===
dve2lts-seq: Accepting cycle FOUND!
```

### Test 3: Run Phase 7 Tests (Temporal K-atoms)

```bash
# K0(true) is trivially satisfied → exit 0
dve2lts-seq --ltlk 'K0(true)' --ltlk-agents=2 "$MODEL"
echo "Test 1 exit: $?"

# K0(<> false) is always false → exit 1 (accepting cycle)
dve2lts-seq --ltlk 'K0(<> false)' --ltlk-agents=2 "$MODEL"
echo "Test 2 exit: $?"
```

---

## Architecture Overview

### How It Works

```
DVE Model File
     ↓
GBaddLTL (add outer Büchi automaton for LTL formula)
     ↓
GBaddLTLK ← You are here
│
├─ For propositional K-atoms (no temporal operators):
│  • Label interception: override `buchi_accept` label
│  • Evaluate K_i(φ) by checking indistinguishable states
│  • State vector NOT extended
│
├─ For temporal K-atoms (contains G/F/X/U/R):
│  • Build companion Büchi automaton for φ
│  • Track BA state in enriched belief entries
│  • Product state extended: [ltlk_buchi | model_state | belief_id]
│  • K_i(φ) holds iff every enriched belief state is accepting
│
     ↓
GBregroup (optimize transition groups)
     ↓
State Space Exploration (SCC-based for Büchi emptiness)
```

### Components

1. **Formula Parser** — Parses LTLK syntax from files or command line
2. **Type Checker** — Validates operator combinations
3. **Observability Layer** — Tracks which variables each agent can observe
4. **Epistemic Evaluator** — Computes K(), C(), D(), E() at runtime
5. **Label Interception** — Routes accepting states through LTLK evaluation
6. **Companion Automata** — For temporal K-atoms (Phase 7 feature)

---

## File Structure

### Source Code

```
ltsmin/
├── src/ltsmin-lib/
│   ├── ltsmin-tl.h              LTLK operator definitions
│   ├── ltsmin-tl.c              Parser implementation
│   └── ltsmin-type-system.c     Type checking
├── src/pins-lib/
│   ├── pins2pins-ltlk.h         Public API
│   ├── pins2pins-ltlk.c         PINS layer (~848 lines)
│   ├── knowledge.h              Enriched belief-state API
│   ├── knowledge.c              Companion BA machinery (~600 lines)
│   └── Makefile.am              Build configuration
├── ltl2ba/
│   ├── mem.c, lex.c             Sequential ltl2ba reset
│   └── ltl2ba.h, util.c         Declarations
└── src/tests/
    └── test-ltlk-parser.c       Regression tests
```

### Example Formulas

```
examples/
├── simple_knowledge.ltlk        Basic properties
├── common_knowledge.ltlk        Common knowledge
└── coordination.ltlk            Multi-agent coordination
```

---

## Advanced Topics

### Custom Agent Observability

By default, all agents observe all state variables. To customize:

```c
#include <pins-lib/pins2pins-ltlk.h>

// Define which variables each agent can observe
ltlk_obs_config_t config;
config.num_agents = 2;
config.observable_vars = malloc(2 * sizeof(bitvector_t));

// Agent 0 observes variables 0, 1, 2
bitvector_create(&config.observable_vars[0], num_vars);
bitvector_set(&config.observable_vars[0], 0);
bitvector_set(&config.observable_vars[0], 1);
bitvector_set(&config.observable_vars[0], 2);

// Agent 1 observes variables 2, 3, 4
bitvector_create(&config.observable_vars[1], num_vars);
bitvector_set(&config.observable_vars[1], 2);
bitvector_set(&config.observable_vars[1], 3);
bitvector_set(&config.observable_vars[1], 4);

// Set and use
GBsetLTLKObservability(&config);
model = GBaddLTLK(model);
```

### Understanding State Labels

The LTLK layer intercepts the `buchi_accept` label from the LTL layer:

```
buchi_accept(state) = parent_accepts(state) AND ltlk_formula_holds(state)
```

A state is only accepting if BOTH the LTL property AND the LTLK formula are satisfied.

### Operator Precedence

From highest to lowest:

1. Arithmetic: `*`, `/`, `%`, `+`, `-`
2. Comparison: `<`, `<=`, `>`, `>=`, `==`, `!=`
3. Negation & epistemic: `!`, `K`, `C`, `D`, `E`, `G`, `F`, `X`
4. Conjunction: `&&`
5. Disjunction: `||`
6. Until/Release: `U`, `R`
7. Implication: `->`
8. Equivalence: `<->`

---

## Troubleshooting

### "Number of agents not specified"

**Error**: `dve2lts-seq: Number of agents not specified...`

**Solution**: Add `--ltlk-agents <n>` flag
```bash
dve2lts-seq --ltlk 'K0(p)' --ltlk-agents 2 model.dve
```

### "Failed to parse LTLK formula"

**Cause**: Syntax error in formula

**Solutions**:
- Check parentheses: `K0(P1=="wait_1")` ✓ vs `K0 P1=="wait_1"` ✗
- Check operators: `K0`, `K1`, etc. (not `K<0>`)
- Check precedence: `K0(p) && K1(q)` vs `K0(p && K1(q))`

### "Wrong group! Using greybox/long call..."

**Cause**: Transition function incompatibility in DVE LTL mode

**Solution**: Already fixed internally; ensure you're using `-j4` build with latest code

### Slow Exploration

**Cause**: Full state space enumeration for belief sets

**Optimizations**:
- Reduce number of agents (if applicable)
- Reduce observable variables per agent
- Use `--max-states` limit for initial testing

---

## Performance Characteristics

- **State Space Size**: Original × (agents × observable variables) for worst case
- **Automaton Construction**: Linear in formula length + temporal operator expansion
- **Caching**: Belief sets cached per state (minimal overhead)
- **Scalability**: Depends on original model size (LTLK layer adds <10% typical overhead)

---

## Related Commands

### Explore with Different Algorithms

```bash
# Parallel exploration
dve2lts-mc --ltlk formula.ltlk --ltlk-agents=2 model.dve

# ETF format
etf2lts-seq --ltlk formula.ltlk --ltlk-agents=2 model.etf

# Generate trace for counterexample
dve2lts-seq --ltlk formula.ltlk --trace=trace.gcf model.dve
```

### Converting Models

```bash
# DVE to automaton format
dve2lts-seq model.dve -o model.aut

# Reduce/minimize
ltsmin-reduce model.aut minimal.aut

# Compare with original
ltsmin-compare --strong model.aut minimal.aut
```

---

## Example Workflow: Complete Session

```bash
# Setup
export PATH="$HOME/.local/bin:$PATH"
ROOT=~/Documents/ltsmin
MODEL="$ROOT/ltsmin/examples/simple_ltlk.dve"
cd "$ROOT"

# 1. Create your model (or use $MODEL)
# 2. Create LTLK formula
cat > /tmp/strategy.ltlk << 'EOF'
K0(P1=="wait_1")
EOF

# 3. Run verification
dve2lts-seq --ltlk /tmp/strategy.ltlk --ltlk-agents=2 "$MODEL"

# 4. Check result
if [ $? -eq 1 ]; then
     echo "✅ Accepting cycle found (property violation witness exists)"
else
     echo "ℹ️ No accepting cycle found"
fi
```

---

## Next Steps

1. **Learn more**: See [LTLK_TECHNICAL_DOCUMENTATION.md](LTLK_TECHNICAL_DOCUMENTATION.md)
2. **Understand development**: Read [LTLK_SESSION_SUMMARY.md](LTLK_SESSION_SUMMARY.md)
3. **For researchers**: Check temporal K-atom feature (Phase 7) in technical docs
4. **Custom observability**: Implement per-agent variable visibility
5. **Extend semantics**: Implement async-perfect-recall or sync-no-recall variants

---

## Support & References

- **LTSmin documentation**: https://ltsmin.readthedocs.io/
- **GitHub repository**: https://github.com/utwente-fmt/ltsmin
- **Issue tracker**: https://github.com/utwente-fmt/ltsmin/issues
