# LTSmin Quick Reference Guide

## Setup

```bash
# Add to PATH (one time)
export PATH="$HOME/.local/bin:$PATH"

# Make permanent by adding to ~/.zshrc or ~/.bash_profile
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
```

## Basic Commands

### Compare Two LTS Files

```bash
# Strong bisimulation (strictest equivalence)
ltsmin-compare --strong file1.aut file2.aut

# Weak bisimulation (ignores internal transitions)
ltsmin-compare --weak file1.aut file2.aut

# Branching bisimulation (allows stuttering)
ltsmin-compare --branching file1.aut file2.aut

# Trace equivalence (same execution paths)
ltsmin-compare --trace file1.aut file2.aut
```

### Convert/Copy LTS Files

```bash
# Streaming copy (memory-efficient)
ltsmin-convert --copy input.aut output.aut

# Load/store copy (faster)
ltsmin-convert --rdwr input.aut output.aut

# Convert to indexed format
ltsmin-convert --index input.aut output.aut

# With segments
ltsmin-convert --copy --segments=4 input.aut output.aut
```

### Reduce LTS

```bash
# Minimize by removing equivalent states
ltsmin-reduce input.aut output.aut

# Using specific equivalence
ltsmin-reduce --weak input.aut output.aut
```

### Extract Information

```bash
# Show transitions and labels
ltsmin-printtrace input.aut

# Print to file
ltsmin-printtrace input.aut > trace.txt
```

## File Format Reference

### AUT Format (Alternating Transition System)

```
des (initial_state, num_transitions, num_states)
(from_state, label, to_state)
(from_state, label, to_state)
...
```

### Example

```
des (0,3,2)          # Start at state 0, 3 transitions, 2 states
(0,"action_a",1)    # State 0 -action_a-> State 1
(1,"action_b",0)    # State 1 -action_b-> State 0
(1,"action_c",1)    # State 1 -action_c-> State 1
```

## Common Workflows

### 1. Verify Two Systems Are Equivalent

```bash
ltsmin-compare --strong system1.aut system2.aut
echo "Exit code: $?"  # 0 = equivalent, >0 = different
```

### 2. Minimize a Large LTS

```bash
# Original file
ltsmin-reduce original.aut minimized.aut

# Verify minimization didn't change behavior
ltsmin-compare --weak original.aut minimized.aut
```

### 3. Convert Between Formats

```bash
# AUT to TRA
ltsmin-convert --copy input.aut output.tra

# Indexed format for faster access
ltsmin-convert --index input.aut output_indexed.aut
```

### 4. Process Multiple Files

```bash
# Convert all AUT files
for file in *.aut; do
    ltsmin-convert --copy "$file" "${file%.aut}_copy.aut"
done

# Compare all pairs
for f1 in *.aut; do
    for f2 in *.aut; do
        if [ "$f1" != "$f2" ]; then
            echo "Comparing $f1 and $f2:"
            ltsmin-compare --strong "$f1" "$f2" && echo "EQUAL" || echo "DIFFERENT"
        fi
    done
done
```

## Equivalence Relations

| Option | Description | Use Case |
|--------|-------------|----------|
| `--strong` | Bisimulation - preserves all observable behavior | Most common |
| `--weak` | Ignores internal/silent transitions | When internals don't matter |
| `--branching` | Allows stuttering on internal transitions | Intermediate strictness |
| `--trace` | Only cares about execution traces | Weakest equivalence |
| `--divergence` | Branching bisimulation sensitive to divergence | Deadlock detection |

## Example: Testing Tools

### Example 1: Verify Installation

```bash
$ ltsmin-compare --version
v3.0.2-147-g07f9bf-dirty

$ which ltsmin-convert
/Users/pzeinaty/.local/bin/ltsmin-convert

$ file $(which ltsmin-compare)
... Mach-O 64-bit arm64 executable
```

### Example 2: Run Included Examples

```bash
cd ~/Documents/ltsmin

# Convert example
ltsmin-convert --copy examples/simple_lts.aut /tmp/test1.aut

# Compare with original
ltsmin-compare --strong examples/simple_lts.aut /tmp/test1.aut
# Output: Files are equivalent ✓

# Compare different systems
ltsmin-compare --strong examples/simple_lts.aut examples/four_state_lts.aut
# Exit code > 0: Systems are different ✓
```

### Example 3: Create and Process Custom LTS

```bash
# Create a simple LTS
cat > /tmp/traffic.aut << 'EOF'
des(0,3,3)
(0,"red_light",1)
(1,"yellow_light",2)
(2,"green_light",0)
EOF

# Verify it's a cycle
ltsmin-printtrace /tmp/traffic.aut

# Convert
ltsmin-convert --copy /tmp/traffic.aut /tmp/traffic_copy.aut

# Compare
ltsmin-compare --strong /tmp/traffic.aut /tmp/traffic_copy.aut
```

## Troubleshooting

### Tool Not Found
```bash
export PATH="$HOME/.local/bin:$PATH"
```

### "task unspecified" Error
```bash
# WRONG: ltsmin-convert input.aut output.aut
# RIGHT:
ltsmin-convert --copy input.aut output.aut
```

### Large Files - Use Streaming
```bash
# For large files, use streaming mode
ltsmin-convert --copy huge_file.aut output.aut  # Memory efficient
```

### Check File Status
```bash
wc -l input.aut              # Check file size
file input.aut              # Check format
ltsmin-printtrace input.aut # Extract info
```

---

## LTL Model Checking

### Prerequisites

```bash
# Verify LTL tools are available
command -v divine       # DiVinE compiler for .dve files
command -v spins        # SpinS compiler for .pml files
command -v dve2lts-seq  # DVE to LTS converter with LTL
```

### Basic LTL Verification

```bash
# DVE model with external LTL file
dve2lts-seq --strategy=scc --ltl property.ltl model.dve

# DVE model with inline LTL formula
dve2lts-seq --strategy=scc --ltl "[] ! bad_state" model.dve

# Promela model (first compile with SpinS)
spins model.pml
prom2lts-seq --strategy=scc model.pml.spins
```

### LTL Operators

| Operator | Meaning | Example |
|----------|---------|---------|
| `[]` | Always (G) | `[] safe` |
| `<>` | Eventually (F) | `<> goal` |
| `U` | Until | `p U q` |
| `!` | Not | `! error` |
| `&&` | And | `p && q` |
| `||` | Or | `p || q` |
| `->` | Implies | `req -> <> ack` |

### Common LTL Patterns

```bash
# Safety: bad state never happens
--ltl "[] ! bad_state"

# Liveness: goal eventually reached
--ltl "<> goal"

# Response: every request gets response
--ltl "[] (request -> <> response)"

# Fairness: infinitely often in good state
--ltl "[]<> good_state"

# Stability: eventually always in good state
--ltl "<>[] good_state"
```

### Exit Codes

- `0` = Property verified ✅
- `1` = Property violated (counterexample found) ❌
- `255` = Verification error

### Example: Elevator Verification

```bash
cd ~/Documents/ltsmin/ltsmin/examples

# Verify elevator.3.dve satisfies elevator.3.ltl
dve2lts-seq --strategy=scc --ltl elevator.3.ltl elevator.3.dve

# Expected output:
# "Empty product with LTL!" = Property SATISFIED ✅
```

---

## LTLK Epistemic Model Checking

### Overview

LTLK extends LTL with **epistemic knowledge operators** for multi-agent systems.
See [LTLK_TECHNICAL_DOCUMENTATION.md](LTLK_TECHNICAL_DOCUMENTATION.md) for the full reference.

### Epistemic Operators

| Operator | Meaning |
|----------|---------|
| `K0(φ)` … `K9(φ)` | Agent i knows φ |
| `E(φ)` | Every agent knows φ |
| `C(φ)` | Common knowledge of φ |
| `D(φ)` | Distributed knowledge of φ |

All LTL temporal operators (`[]`, `<>`, `X`, `U`, `R`) can be used inside K-atoms or outside.

### Basic LTLK Verification

```bash
# From file
dve2lts-seq --ltlk formula.ltlk --ltlk-agents=2 model.dve

# Inline formula
dve2lts-seq --ltlk 'K0(P1=="wait_1")' --ltlk-agents=2 model.dve

# Temporal inside K (companion automaton)
dve2lts-seq --ltlk 'K0(<> done)' --ltlk-agents=2 model.dve
dve2lts-seq --ltlk '<> K0([] safe)' --ltlk-agents=2 model.dve
```

### LTLK Formula File Syntax

```
// Line comment
K0(P1=="wait_1")                  // agent 0 knows P1 is waiting
E(x > 0)                          // everyone knows x is positive
C(done)                           // common knowledge of done
D(secret == 1)                    // distributed knowledge
K0(a) && K1(b)                    // conjunction
<> (K0(p) && K1(q))               // temporal + epistemic
K0(<> reachable)                  // agent knows φ will eventually hold
```

### Exit Codes

- `0` = Property satisfied (empty product with LTLK automaton) ✅
- `1` = Property violated (accepting cycle found) ❌

### Verified Test Formulas

```bash
export PATH="$HOME/.local/bin:/Users/pzeinaty/Documents/ltsmin/divine2/_build/tools:$PATH"
cd ~/Documents/ltsmin/ltsmin/examples

# Propositional K-atoms (Phase 1–6)
for f in always_false k_test e_test c_test d_test; do
  echo "=== $f ==="
  dve2lts-seq --ltlk=${f}.ltlk --ltlk-agents=2 simple_ltlk.dve 2>&1 | grep -E "cycle|Empty"
done

# Temporal K-atoms (Phase 7 companion automaton)
dve2lts-seq --ltlk 'K0(true)' --ltlk-agents=2 simple_ltlk.dve   # exit 0
dve2lts-seq --ltlk 'K0(<> false)' --ltlk-agents=2 simple_ltlk.dve  # exit 1
```

### Performance Options

```bash
# Multi-core verification
dve2lts-mc --strategy=scc --ltl property.ltl model.dve

# Limit state space exploration
dve2lts-seq --max=1000000 --ltl property.ltl model.dve

# Generate counterexample trace
dve2lts-seq --strategy=scc --ltl property.ltl --trace=trace.gcf model.dve
```

### Available Example Models

Located in `ltsmin/examples/`:

| Model | Property | Type |
|-------|----------|------|
| `elevator.3.dve` | `elevator.3.ltl` | Elevator system |
| `iprotocol.2.dve` | `iprotocol.2.ltl` | Network protocol |
| `anderson.1.prop4.dve` | (embedded) | Mutual exclusion |
| `gear.1.dve` | - | Gear shifting |
| `fgs.promela` | - | Promela example |

---

## Performance Tips

1. **Use streaming copy** for large files: `--copy` instead of `--rdwr`
2. **Use indexed format** for repeated access: `--index`
3. **Minimize before comparing** large systems
4. **Use weak equivalence** if internal details don't matter

## Resources

- **Full Documentation**: https://ltsmin.readthedocs.io/
- **GitHub Repository**: https://github.com/utwente-fmt/ltsmin
- **Bug Reports**: https://github.com/utwente-fmt/ltsmin/issues
- **Mailing List**: ltsmin-support@lists.utwente.nl

## Installed Tools Summary

```
Core Tools:
  ltsmin-compare       - Compare LTS files
  ltsmin-convert       - Transform LTS formats
  ltsmin-reduce        - Minimize LTS
  ltsmin-printtrace    - Extract transitions

Format Converters (require model compilers):
  dve2lts-seq          - DiVinE models (requires DiVinE)
  etf2lts-seq          - ETF format
  pnml2lts-seq         - Petri nets (requires XML2)
  pins2lts-seq         - PINS interface
  prom2lts-seq         - Process models
```

---

**Last Updated**: 12 March 2026  
**Platform**: Apple Silicon (ARM64) macOS  
**LTSmin Version**: 3.0.2
