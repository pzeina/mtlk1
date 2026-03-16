# LTSmin Installation & Usage Guide for Apple Silicon

## Overview

This guide documents the complete installation process for LTSmin v3.0.2 on Apple Silicon (ARM64) macOS, including all workarounds and fixes applied, plus practical examples for getting started.

**Status**: ✅ Successfully installed and tested on Apple Silicon (aarch64-apple-darwin25.3.0)

---

## Table of Contents

1. [Installation Overview](#installation-overview)
2. [Prerequisites](#prerequisites)
3. [Installation Steps](#installation-steps)
4. [Divine2 & LTL Setup](#divine2--ltl-setup) ⭐ NEW
5. [Issues & Fixes Applied](#issues--fixes-applied)
6. [Verification](#verification)
7. [Quick Start Examples](#quick-start-examples)
8. [LTL Model Checking Examples](#ltl-model-checking-examples) ⭐ NEW
9. [Available Tools](#available-tools)
10. [Troubleshooting](#troubleshooting)

---

## Installation Overview

LTSmin is a model checking toolset that requires:
- Autotools (autoconf, automake, libtool)
- A C/C++ compiler (gcc/clang)
- Standard development libraries

The installation path used in this guide:
```
~/Documents/ltsmin/
├── ltsmin/              # LTSmin source code
├── examples/            # Test examples
└── INSTALLATION.md      # This file
```

---

## Prerequisites

### Install Homebrew Dependencies

```bash
brew install git autoconf automake libtool pkgconf gcc
```

This provides:
- **autoconf** & **automake**: Build system generators
- **libtool**: Shared library support
- **pkgconf**: Package configuration tool
- **gcc**: C/C++ compiler with ARM64 support

### Clone LTSmin Repository

```bash
cd ~/Documents
git clone https://github.com/utwente-fmt/ltsmin.git
cd ltsmin/ltsmin
git submodule update --init --recursive
```

---

## Installation Steps

### Step 1: Generate Configure Script

```bash
cd ~/Documents/ltsmin/ltsmin
./ltsminreconf
```

This runs:
- `autoreconf -vfi` to generate the configure script from configure.ac
- Takes 1-2 minutes

### Step 2: Run Configure with Fixes Applied

**⚠️ Important**: There are two bugs in the generated configure script for Apple Silicon that need workarounds.

#### Bug 1: Shell Syntax Error in configure (Line 26049)

The configure script has malformed case statements. Fix with:

```bash
sed -i '' '26899d' configure
```

This removes an orphaned closing parenthesis that causes a syntax error.

#### Bug 2: Configure Command

Run configure with `--disable-dependency-tracking` (matches the project CI):

```bash
./configure --disable-dependency-tracking --prefix=$HOME/.local
```

### Step 3: Apply ARM64 Assembly Fixes

Edit `src/mc-lib/atomics.h` to use ARM64-specific instructions instead of x86 instructions.

**Change 1**: Replace `mfence` instruction (x86 only)

```c
// BEFORE:
#define mfence() { asm volatile("mfence" ::: "memory"); }

// AFTER:
#ifdef __aarch64__
   #define mfence() { asm volatile("dmb sy" ::: "memory"); }
#else
   #define mfence() { asm volatile("mfence" ::: "memory"); }
#endif
```

**Change 2**: Replace `pause` instruction (x86 only)

```c
// BEFORE:
#define cpu_relax() asm volatile("pause\n": : :"memory")

// AFTER:
#ifdef __aarch64__
   #define cpu_relax() asm volatile("yield\n": : :"memory")
#else
   #define cpu_relax() asm volatile("pause\n": : :"memory")
#endif
```

### Step 4: Build LTSmin

```bash
make -j$(sysctl -n hw.ncpu)
```

- Compiles all tools (dve2lts, etf2lts, pnml2lts, etc.)
- Takes 2-5 minutes depending on system
- Produces 30+ command-line tools

### Step 5: Install

```bash
make install
```

- Installs binaries to `$HOME/.local/bin`
- Documentation to `$HOME/.local/share/doc/ltsmin`

### Step 6: Configure PATH

Add to your shell profile (`~/.zshrc` or `~/.bash_profile`):

```bash
export PATH="$HOME/.local/bin:$PATH"
```

---

## Divine2 & LTL Setup

DiVinE 2.0 is an LTL model checker for discrete-time linear temporal logic formulas. LTSmin integrates with DiVinE to compile `.dve` model files and SpinS for Promela models (`.pml`).

**Status**: ✅ Both DiVinE and SpinS configured and tested on Apple Silicon

### Prerequisites

Both tools are already included in this repository:
- **DiVinE 2**: Located in `~/Documents/ltsmin/divine2/`
- **SpinS**: Located in `~/Documents/ltsmin/ltsmin/spins/`

CMake is required for building DiVinE:
```bash
brew install cmake
```

---

### Quick Setup (Recommended for Apple Silicon)

The following approach uses the pre-built DiVinE binary and configures SpinS classpath:

#### Step 1: Build DiVinE (if not already built)

```bash
cd ~/Documents/ltsmin/divine2
mkdir -p _build
cd _build

cmake .. -DGUI=OFF -DMURPHI=OFF -DHOARD=OFF
make -j$(sysctl -n hw.ncpu)
```

**Note**: Fixes for CMake and wibble headers are already applied in the repository.

#### Step 2: Create Symlinks for Tool Access

```bash
# Link DiVinE binary to PATH
ln -sf ~/Documents/ltsmin/divine2/_build/tools/divine ~/.local/bin/divine

# Configure SpinS classpath (required by the spins launcher)
mkdir -p ~/.local/share/ltsmin
ln -sf ~/Documents/ltsmin/ltsmin/spins/spins.jar ~/.local/share/ltsmin/spins.jar
```

#### Step 3: Update Shell PATH

Add to `~/.zshrc` or `~/.bash_profile`:

```bash
# LTSmin/DiVinE/SpinS tools
export PATH="$HOME/.local/bin:$PATH"
```

Then reload:
```bash
source ~/.zshrc
```

#### Step 4: Verify Installation

```bash
# Test DiVinE
divine --help

# Test SpinS (should show usage)
spins --help

# Test dve2lts-seq (LTSmin DVE frontend)
dve2lts-seq --help | grep -i ltl
```

Expected output:
```
/Users/pzeinaty/.local/bin/divine
Usage: DiVinE [options] <command> ...

SpinS Promela Compiler - version 1.1
...

LTL options
      --ltl=<ltl-file>.ltl|<ltl formula>
```

---

### What Was Configured

1. **DiVinE Binary**: Built from source in `divine2/_build/tools/divine`
   - Symlinked to `~/.local/bin/divine`
   - Used internally by `dve2lts-seq` to compile `.dve` models

2. **SpinS JAR**: Java-based Promela compiler
   - Classpath symlink at `~/.local/share/ltsmin/spins.jar`
   - The `/usr/local/bin/spins` launcher script expects this location
   - Used by `prom2lts-seq` for Promela models

3. **LTSmin LTL Tools**: Already installed in Step 5 of main installation
   - `dve2lts-seq` - DVE model checker with LTL support
   - `prom2lts-seq` - Promela model checker with LTL support
   - Both use `--strategy=scc` for LTL verification

---

### LTL Model Checking Workflow

LTSmin supports LTL model checking through multiple front-ends:

#### 1. DVE Models (DiVinE Format)

```bash
# Basic syntax
dve2lts-seq --strategy=scc --ltl <formula.ltl> <model.dve>

# Example with bundled model
cd ~/Documents/ltsmin/ltsmin/examples
dve2lts-seq --strategy=scc --ltl elevator.3.ltl elevator.3.dve
```

**Output explanation**:
- `Empty product with LTL!` = Property satisfied (no accepting cycles found)
- State space statistics show exploration progress
- Exit code 0 = verification completed successfully

#### 2. Promela Models (SpinS)

```bash
# Compile Promela to C
spins model.pml

# Then use prom2lts-seq
prom2lts-seq --strategy=scc --ltl formula.ltl model.pml.spins
```

#### 3. LTL Formula Syntax

LTL formulas can be:
- **Inline**: `--ltl "[]<> p"`
- **File**: `--ltl property.ltl`

Common operators:
- `[]` - Always (G)
- `<>` - Eventually (F)
- `U` - Until
- `!` - Not
- `&&` - And
- `||` - Or

---

### Example: Running LTL Verification

```bash
# Set PATH for current session
export PATH="$HOME/.local/bin:$PATH"

# Navigate to examples
cd ~/Documents/ltsmin/ltsmin/examples

# Run LTL check (elevator example)
dve2lts-seq --strategy=scc --ltl elevator.3.ltl elevator.3.dve
```

**Expected output**:
```
dve2lts-seq: Precompiled divine module initialized
dve2lts-seq: Loading model from elevator.3.dve
dve2lts-seq: LTL layer: formula: elevator.3.ltl
dve2lts-seq: Using Spin LTL semantics
dve2lts-seq: buchi has 2 states
dve2lts-seq: Running scc search strategy
dve2lts-seq: explored 35974 levels ~100000 states ~250044 transitions
dve2lts-seq: explored 50796 levels ~200000 states ~521236 transitions
dve2lts-seq: explored 54270 levels ~400000 states ~1111674 transitions
dve2lts-seq: Empty product with LTL!
dve2lts-seq: state space 54270 levels, 495463 states 1374477 transitions
```

**Interpretation**:
- ✅ **Empty product** = LTL property is satisfied
- State space fully explored (495,463 states, 1,374,477 transitions)
- No counterexample found

---

### Available DVE Examples

Located in `~/Documents/ltsmin/ltsmin/examples/`:

| Model | LTL Property | Description |
|-------|--------------|-------------|
| `elevator.3.dve` | `elevator.3.ltl` | Elevator system (3 floors) |
| `iprotocol.2.dve` | `iprotocol.2.ltl` | Network protocol |
| `anderson.1.prop4.dve` | (embedded) | Mutual exclusion |
| `gear.1.dve` | - | Gear shifting model |

Check DiVinE examples in `~/Documents/ltsmin/divine2/examples/`:
- `peterson-liveness.dve` - Peterson mutual exclusion
- `peterson-naive.dve` - Naive Peterson algorithm
- `shuffle.dve` - Card shuffling protocol

---

### Troubleshooting LTL Setup

#### Problem: `divine: command not found`

**Solution**:
```bash
# Verify symlink exists
ls -la ~/.local/bin/divine

# If missing, recreate
ln -sf ~/Documents/ltsmin/divine2/_build/tools/divine ~/.local/bin/divine

# Add to PATH
export PATH="$HOME/.local/bin:$PATH"
```

#### Problem: SpinS classpath error

**Solution**:
```bash
# Verify spins.jar symlink
ls -la ~/.local/share/ltsmin/spins.jar

# If missing, recreate
mkdir -p ~/.local/share/ltsmin
ln -sf ~/Documents/ltsmin/ltsmin/spins/spins.jar ~/.local/share/ltsmin/spins.jar
```

#### Problem: `dve2lts-seq` can't find divine

**Solution**:
```bash
# dve2lts-seq auto-detects divine if on PATH
which divine

# Should output: /Users/pzeinaty/.local/bin/divine
```

---

## Issues & Fixes Applied

### LTSmin Fixes

#### Issue 1: Configure Script Syntax Error

**Problem**: 
```
./configure: line 26049: syntax error near unexpected token `newline'
./configure: line 26049: `yes:'
```

**Root Cause**: Autoconf 2.72 (latest version) appears to generate malformed case statement syntax with an orphaned closing parenthesis.

**Fix**: Remove orphaned `)` on line 26899:
```bash
sed -i '' '26899d' configure
```

#### Issue 2: x86-Only Assembly Instructions

**Problem**:
```
error: invalid instruction 'pause' on this CPU
error: unknown operand for instruction 'mfence'
```

**Root Cause**: Apple Silicon (ARM64) does not support x86 instructions like `pause` and `mfence`.

**Fix**: Add architecture-specific conditional compilation in [src/mc-lib/atomics.h](ltsmin/src/mc-lib/atomics.h):
- `yield` (ARM64) replaces `pause` (x86)
- `dmb sy` (ARM64) replaces `mfence` (x86)

#### Issue 3: Optional Dependencies

**Missing but non-essential**:
- Apache Ant (Java build tool) - only needed for SpinS module
- MPI compilers - only needed for distributed model checking
- Divine compiler - only needed for DVE (.dve) file compilation

These generate warnings but don't prevent successful compilation.

### Divine2 Fixes

If you're building the included divine2 directory, the following fixes have been applied:

#### CMakeLists.txt Changes

**File**: `divine2/CMakeLists.txt`
- Line 1: Updated minimum CMake version from 2.4.7 to 3.10
- Lines 6-8: Removed unsupported CMP0002 policy
- Line 155: Commented out `add_subdirectory( lpsolve )` 
- Line 188: Commented out `add_dependencies( check functional )`
- Line 191: Commented out `add_subdirectory( test )`

**File**: `divine2/tools/CMakeLists.txt`
- Lines 43-47: Commented out `divine.probabilistic` executable build (depends on lpsolve)

#### Wibble Header Changes

**Files affected**: `divine2/wibble/empty.h`, `divine2/wibble/singleton.h`, `divine2/wibble/mixin.h`, `divine2/wibble/range.h`
- Replaced GCC-internal header `<bits/stl_iterator_base_types.h>` with standard `<iterator>`
- Removed GCC extension header `<ext/algorithm>`

These changes ensure compatibility with Apple's clang compiler and libc++ standard library.

**For complete technical details**, see [DIVINE2_CHANGES.md](DIVINE2_CHANGES.md) which documents:
- Exact line numbers for each change
- Before/after code snippets
- Rationale for each modification
- Build instructions and verification steps


---

## Verification

### 1. Check Installation

```bash
ls -la $HOME/.local/bin/ltsmin*
```

Should show:
```
-rwxr-xr-x  ltsmin-compare
-rwxr-xr-x  ltsmin-convert
-rwxr-xr-x  ltsmin-printtrace
-rwxr-xr-x  ltsmin-reduce
... (4 tools)
```

### 2. Check Version

```bash
export PATH="$HOME/.local/bin:$PATH"
ltsmin-compare --version
```

Expected output: `v3.0.2-147-g07f9bf-dirty` (or similar)

### 3. Verify Architecture

```bash
file $(which ltsmin-compare)
```

Should show: `Mach-O 64-bit arm64 executable`

---

## Quick Start Examples

### Example Files

Two simple LTS (Labeled Transition System) files are provided in `examples/`:

**[examples/simple_lts.aut](examples/simple_lts.aut)** - 3-state system:
```
des (0,2,3)
(0,a,1)
(0,b,2)
(1,c,0)
```

**[examples/four_state_lts.aut](examples/four_state_lts.aut)** - 4-state system:
```
des(0,4,4)
(0,"action_a",1)
(0,"action_b",2)
(1,"action_c",3)
(2,"action_d",0)
```

### Using the Examples

#### 1. Convert/Copy an LTS File

```bash
export PATH="$HOME/.local/bin:$PATH"
cd ~/Documents/ltsmin

ltsmin-convert --copy examples/simple_lts.aut /tmp/simple_copy.aut
```

Output:
```
ltsmin-convert: streaming copy from examples/simple_lts.aut to /tmp/simple_copy.aut
ltsmin-convert: done
```

#### 2. Compare Two LTS Files

```bash
ltsmin-compare --strong examples/simple_lts.aut /tmp/simple_copy.aut
```

Output:
```
ltsmin-compare: reading examples/simple_lts.aut
ltsmin-compare: first LTS has 3 states and 3 transitions
ltsmin-compare: reading /tmp/simple_copy.aut
ltsmin-compare: second LTS has 3 states and 3 transitions
ltsmin-compare: LTSs are equivalent
```

Exit code 0 = files are equivalent ✓

#### 3. Reduce an LTS (Minimize States)

```bash
ltsmin-reduce examples/four_state_lts.aut /tmp/four_reduced.aut
```

#### 4. Compare Different Systems

```bash
# These should NOT be equivalent
ltsmin-compare --strong examples/simple_lts.aut examples/four_state_lts.aut
```

Exit code > 0 = files are NOT equivalent

#### 5. Extract Transitions

```bash
ltsmin-printtrace examples/simple_lts.aut
```

Shows all transitions and labels in the LTS.

---

## LTL Model Checking Examples

### Prerequisites

Ensure Divine2 and SpinS are configured (see [Divine2 & LTL Setup](#divine2--ltl-setup) section):

```bash
# Verify tools are available
command -v divine
command -v spins
command -v dve2lts-seq
```

### Example 1: Elevator System Verification

This example verifies liveness and safety properties of a 3-floor elevator system.

**Model**: `ltsmin/examples/elevator.3.dve`  
**Property**: `ltsmin/examples/elevator.3.ltl`  
**Property statement**: "All requests are eventually served"

```bash
cd ~/Documents/ltsmin/ltsmin/examples

# Run LTL verification with strongly connected component strategy
dve2lts-seq --strategy=scc --ltl elevator.3.ltl elevator.3.dve
```

**Expected Output**:
```
dve2lts-seq: Precompiled divine module initialized
dve2lts-seq: Loading model from elevator.3.dve
dve2lts-seq: LTL layer: formula: elevator.3.ltl
dve2lts-seq: Using Spin LTL semantics
dve2lts-seq: buchi has 2 states
dve2lts-seq: Running scc search strategy
dve2lts-seq: explored 35974 levels ~100000 states ~250044 transitions
dve2lts-seq: explored 50796 levels ~200000 states ~521236 transitions
dve2lts-seq: explored 54270 levels ~400000 states ~1111674 transitions
dve2lts-seq: Empty product with LTL!
dve2lts-seq: state space 54270 levels, 495463 states 1374477 transitions
```

**Interpretation**:
- ✅ **Empty product with LTL!** = Property is SATISFIED
- State space fully explored (495,463 states, 1,374,477 transitions)
- No counterexample found (no accepting cycles in the product automaton)

### Example 2: Protocol Verification

Check the iprotocol model for deadlock freedom:

```bash
cd ~/Documents/ltsmin/ltsmin/examples
dve2lts-seq --strategy=scc --ltl iprotocol.2.ltl iprotocol.2.dve
```

### Example 3: Inline LTL Formula

Instead of using an external `.ltl` file, you can specify formulas inline:

```bash
# Check if property p holds infinitely often
dve2lts-seq --strategy=scc --ltl "[]<> p" model.dve

# Check if p eventually holds globally
dve2lts-seq --strategy=scc --ltl "<>[] p" model.dve
```

### Example 4: Promela Model Checking

LTSmin also supports Promela models via SpinS:

```bash
cd ~/Documents/ltsmin/ltsmin/examples

# Compile Promela to C
spins fgs.promela

# Output: fgs.promela.spins (C source file)

# Run model checking (if LTL property defined)
# prom2lts-seq --strategy=scc fgs.promela.spins
```

### LTL Operators Quick Reference

| Operator | Meaning | Example |
|----------|---------|---------|
| `[]` | Always (Globally) | `[] safe` - safe is always true |
| `<>` | Eventually (Finally) | `<> goal` - goal is eventually reached |
| `U` | Until | `p U q` - p holds until q becomes true |
| `!` | Negation | `! error` - error never occurs |
| `&&` | Conjunction | `p && q` - both p and q hold |
| `||` | Disjunction | `p || q` - either p or q holds |
| `->` | Implication | `req -> <> ack` - request implies eventual acknowledgment |

### Common LTL Patterns

```bash
# Safety: Bad state never occurs
--ltl "[] ! bad_state"

# Liveness: Good state eventually occurs
--ltl "<> good_state"

# Response: Every request is eventually answered
--ltl "[] (request -> <> response)"

# Fairness: Infinitely often in good state
--ltl "[]<> good_state"

# Stability: Eventually always in good state
--ltl "<>[] good_state"
```

### Exit Codes

| Code | Meaning |
|------|---------|
| `0` | Property verified (no counterexample found) |
| `1` | Property violated (counterexample exists) |
| `255` | Error during verification (tool failure) |

### Performance Tips

1. **Use SCC strategy** for LTL: `--strategy=scc` (optimized for cycle detection)
2. **Enable parallel verification**: Use `dve2lts-mc` instead of `dve2lts-seq` for multi-core
3. **Limit state space**: Use `--max` option to bound exploration
4. **Trace generation**: Use `--trace=trace.gcf` to save counterexample traces

---

## Available Tools

After installation, these tools are available in `$HOME/.local/bin/`:

### Core LTS Manipulation
- **ltsmin-compare** - Compare two LTS files (strong/weak/branching bisimulation)
- **ltsmin-convert** - Transform LTS formats (copy, index, segment)
- **ltsmin-reduce** - Minimize LTS by removing equivalent states
- **ltsmin-printtrace** - Extract and display transitions

### Model Format Converters
- **dve2lts-seq** ↔ DVE (DiVinE) models → LTS (requires DiVinE compiler)
- **etf2lts-seq** ↔ ETF format → LTS
- **pnml2lts-seq** ↔ Petri nets → LTS (requires XML2)
- **prom2lts-seq** ↔ Process mining → LTS
- **pins2lts-seq** ↔ PINS interface → LTS

### Distributed Versions (requires MPI)
- `dve2lts-dist`, `etf2lts-dist`, `pnml2lts-dist`, etc.

### Symbolic/MC Versions (advanced)
- `dve2lts-sym`, `dve2lts-mc`, etc.

---

## File Formats

### AUT Format (Used in Examples)

```
des (initial_state, num_transitions, num_states)
(from_state, label, to_state)
(from_state, label, to_state)
...
```

Example:
```
des (0,2,3)
(0,a,1)
(0,b,2)
```

- **Line 1**: 3 states (0,1,2), 2 transitions, initial state is 0
- **Lines 2+**: State transitions with labels

### Other Supported Formats
- **ETF** - Extended Timed Format (time extensions)
- **TRA** - Transition relation format
- **BCG** - Compositional verification format
- And many others

---

## Environment Variables

Optional environment variables for LTSmin:

```bash
# Set work directory for temporary files
export LTSMIN_WORK_DIR=/tmp

# Enable verbose output
export LTSMIN_VERBOSE=1

# Set memory limits
export LTSMIN_MAX_MEMORY=4G
```

---

## Troubleshooting

### Problem: "ltsmin: command not found"

**Solution**: Add to PATH:
```bash
export PATH="$HOME/.local/bin:$PATH"
```

Make permanent by adding to `~/.zshrc` or `~/.bash_profile`.

### Problem: "bad option" errors in ltsmin-convert

**Solution**: Specify operation type:
```bash
# WRONG:
ltsmin-convert input.aut output.aut

# CORRECT:
ltsmin-convert --copy input.aut output.aut
# or
ltsmin-convert --rdwr input.aut output.aut
```

### Problem: "dve2lts-seq: divine: command not found"

**Solution**: Install DiVinE compiler (optional):
```bash
# Not available via Homebrew on Apple Silicon
# Download from: http://fmt.cs.utwente.nl/tools/ltsmin/
```

LTSmin still works for other model formats without DiVinE.

### Problem: Build fails with "pause" instruction error

**Solution**: This guide already includes the fix. If building again:
1. Edit `ltsmin/src/mc-lib/atomics.h`
2. Apply ARM64 conditional assembly changes (see "Apply ARM64 Assembly Fixes" section)
3. Run `make -j8` again

### Problem: Configure script errors

**Solution**: Regenerate and re-patch:
```bash
cd ltsmin
rm configure
./ltsminreconf
sed -i '' '26899d' configure
./configure --disable-dependency-tracking --prefix=$HOME/.local
```

---

## Building from Source Again

If you need to rebuild or install on another Apple Silicon system:

```bash
cd ~/Documents/ltsmin/ltsmin

# Clean (if needed)
# Note: no 'make clean' target available, so just reconfigure
rm configure config.status

# Regenerate
./ltsminreconf

# Patch
sed -i '' '26899d' configure

# Apply ARM64 fixes to atomics.h
# (edit src/mc-lib/atomics.h as described above)

# Configure
./configure --disable-dependency-tracking --prefix=$HOME/.local

# Build & Install
make -j$(sysctl -n hw.ncpu)
make install
```

---

## Documentation

Full LTSmin documentation available at:
- https://ltsmin.readthedocs.io/
- GitHub: https://github.com/utwente-fmt/ltsmin

---

## Summary

| Item | Status |
|------|--------|
| Installation | ✅ Complete |
| Platform | Apple Silicon (ARM64) |
| Version | v3.0.2 |
| Build Status | ✅ Successful |
| Core Tools | ✅ Working |
| Examples | ✅ Provided |
| Tested On | aarch64-apple-darwin25.3.0 |

Once PATH is configured, all tools are ready to use!
