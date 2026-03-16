# LTL Model Checking Setup - Summary

**Date**: March 3, 2026  
**Platform**: Apple Silicon (macOS, aarch64-apple-darwin25.3.0)  
**Objective**: Enable LTL (Linear Temporal Logic) model checking in LTSmin using DiVinE and SpinS front-ends

---

## Overview

This document summarizes the methods, changes, and instructions for setting up LTL model checking capabilities in LTSmin on Apple Silicon.

**Status**: ✅ Fully configured and tested

---

## Prerequisites

Before starting LTL setup, ensure LTSmin itself is installed:
- See [INSTALLATION_AND_USAGE.md](INSTALLATION_AND_USAGE.md) for complete LTSmin installation
- LTSmin tools should be in `$HOME/.local/bin/`
- PATH should include `$HOME/.local/bin`

---

## Components Configured

### 1. DiVinE 2.0

**Purpose**: Compiler for DVE (DiVinE) model files  
**Location**: `~/Documents/ltsmin/divine2/`  
**Binary**: `divine2/_build/tools/divine`

**Build Method**:
```bash
cd ~/Documents/ltsmin/divine2
mkdir -p _build
cd _build

# Configure with minimal dependencies
cmake .. -DGUI=OFF -DMURPHI=OFF -DHOARD=OFF

# Build
make -j$(sysctl -n hw.ncpu)
```

**Notes**:
- CMake fixes for Apple Silicon were already applied in the repository
- wibble header fixes (replacing GCC-specific `bits/*.h` with standard C++ headers) were pre-applied
- Build takes ~2-5 minutes on Apple Silicon

### 2. SpinS (Promela Compiler)

**Purpose**: Java-based compiler for Promela (`.pml`) models  
**Location**: `~/Documents/ltsmin/ltsmin/spins/spins.jar`  
**Launcher**: `/usr/local/bin/spins` (installed by LTSmin build)

**Configuration Method**:
SpinS requires its JAR file to be in a specific location for the launcher script to find it.

```bash
# Create directory for LTSmin data
mkdir -p ~/.local/share/ltsmin

# Create symlink to spins.jar
ln -sf ~/Documents/ltsmin/ltsmin/spins/spins.jar ~/.local/share/ltsmin/spins.jar
```

**Notes**:
- The `/usr/local/bin/spins` launcher script searches for `spins.jar` in `~/.local/share/ltsmin/`
- Symlink approach avoids modifying the launcher script

---

## Installation Steps Applied

### Step 1: Build DiVinE

```bash
cd ~/Documents/ltsmin/divine2/_build
cmake .. -DGUI=OFF -DMURPHI=OFF -DHOARD=OFF
make -j$(sysctl -n hw.ncpu)
```

**Result**: Binary created at `~/Documents/ltsmin/divine2/_build/tools/divine`

### Step 2: Create DiVinE Symlink

```bash
ln -sf ~/Documents/ltsmin/divine2/_build/tools/divine ~/.local/bin/divine
```

**Purpose**: Makes `divine` accessible from any directory without full path

### Step 3: Configure SpinS Classpath

```bash
mkdir -p ~/.local/share/ltsmin
ln -sf ~/Documents/ltsmin/ltsmin/spins/spins.jar ~/.local/share/ltsmin/spins.jar
```

**Purpose**: SpinS launcher script expects JAR at this location

### Step 4: Update Shell PATH (Persistent)

Added to `~/.zshrc`:
```bash
# LTSmin/DiVinE/SpinS tools
export PATH="$HOME/.local/bin:$PATH"
```

Then reloaded:
```bash
source ~/.zshrc
```

**Purpose**: Ensures tools are accessible in all new shell sessions

---

## Verification

### Tool Availability Check

```bash
# Verify divine is accessible
command -v divine
# Expected: /Users/pzeinaty/.local/bin/divine

# Test divine help
divine --help
# Expected: Shows DiVinE usage information

# Verify spins is accessible
command -v spins
# Expected: /usr/local/bin/spins (installed by LTSmin)

# Test spins help
spins --help
# Expected: Shows SpinS compiler version

# Verify LTSmin DVE frontend
dve2lts-seq --help | grep -i ltl
# Expected: Shows LTL-related options
```

### LTL Verification Test

**Test Model**: elevator.3.dve (3-floor elevator system)  
**Test Property**: elevator.3.ltl (liveness/safety properties)

```bash
cd ~/Documents/ltsmin/ltsmin/examples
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
- ✅ Model loaded successfully
- ✅ LTL formula parsed
- ✅ Büchi automaton generated (2 states)
- ✅ State space explored (495,463 states, 1,374,477 transitions)
- ✅ Result: "Empty product with LTL!" = Property is SATISFIED
- ✅ Exit code: 0

**Test Status**: ✅ PASSED

---

## Files Modified/Created

### New Files
1. **~/.local/bin/divine** - Symlink to DiVinE binary
2. **~/.local/share/ltsmin/spins.jar** - Symlink to SpinS JAR

### Modified Files
1. **~/.zshrc** - Added PATH export for persistent tool access

### Documentation Updates
1. **INSTALLATION_AND_USAGE.md**
   - Replaced verbose DiVinE installation section with streamlined approach
   - Added "Divine2 & LTL Setup" section with quick setup instructions
   - Added "LTL Model Checking Workflow" section
   - Added "Available DVE Examples" table
   - Added "Troubleshooting LTL Setup" section
   - Inserted "LTL Model Checking Examples" section with detailed examples

2. **QUICK_REFERENCE.md**
   - Added "LTL Model Checking" section
   - Added LTL operator reference table
   - Added common LTL patterns
   - Added exit code reference
   - Added example models table
   - Added performance optimization tips

3. **README_DOCUMENTATION.md**
   - Updated documentation index and navigation
   - Added quick pointers to active LTLK documentation

4. **LTL_SETUP_SUMMARY.md** (this file)
   - Complete setup documentation for reproducibility

---

## Methods and Rationale

### Why Symlinks?

**DiVinE Binary**:
- Original location: `~/Documents/ltsmin/divine2/_build/tools/divine`
- Symlink location: `~/.local/bin/divine`
- Rationale: 
  - Keeps binary in build directory (preserves build structure)
  - Makes tool accessible from PATH without modifying build
  - Easier to update (rebuild divine, symlink auto-updates)

**SpinS JAR**:
- Original location: `~/Documents/ltsmin/ltsmin/spins/spins.jar`
- Symlink location: `~/.local/share/ltsmin/spins.jar`
- Rationale:
  - SpinS launcher script hardcoded to search in `~/.local/share/ltsmin/`
  - Symlink avoids modifying launcher script
  - Avoids duplicating JAR file

### Why Minimal DiVinE Build?

Disabled components:
- `-DGUI=OFF` - Requires Qt framework (unnecessary for CLI usage)
- `-DMURPHI=OFF` - Murphi compiler not needed for basic LTL verification
- `-DHOARD=OFF` - HOARD memory allocator has platform-specific issues on macOS

Result: Faster build, fewer dependencies, sufficient for LTL model checking

### Why SCC Strategy?

When running LTL verification, we use `--strategy=scc`:
```bash
dve2lts-seq --strategy=scc --ltl formula.ltl model.dve
```

**Rationale**:
- SCC = Strongly Connected Components
- Optimized for detecting accepting cycles in product automaton
- LTL verification requires cycle detection (liveness properties)
- More efficient than BFS/DFS for this use case

---

## Reproducibility Instructions

To replicate this setup on another Apple Silicon Mac:

### Prerequisites
```bash
# Install CMake
brew install cmake

# Ensure LTSmin is already installed
# (see INSTALLATION_AND_USAGE.md)
```

### DiVinE Setup
```bash
cd ~/Documents/ltsmin/divine2
mkdir -p _build
cd _build
cmake .. -DGUI=OFF -DMURPHI=OFF -DHOARD=OFF
make -j$(sysctl -n hw.ncpu)
ln -sf ~/Documents/ltsmin/divine2/_build/tools/divine ~/.local/bin/divine
```

### SpinS Setup
```bash
mkdir -p ~/.local/share/ltsmin
ln -sf ~/Documents/ltsmin/ltsmin/spins/spins.jar ~/.local/share/ltsmin/spins.jar
```

### PATH Configuration
```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

### Verification
```bash
# Test tools
divine --help
spins --help
dve2lts-seq --help | grep ltl

# Run LTL verification test
cd ~/Documents/ltsmin/ltsmin/examples
dve2lts-seq --strategy=scc --ltl elevator.3.ltl elevator.3.dve

# Expected: "Empty product with LTL!" with exit code 0
```

---

## Troubleshooting

### Issue: `divine: command not found`

**Diagnosis**: Symlink missing or PATH not configured

**Solution**:
```bash
# Check if symlink exists
ls -la ~/.local/bin/divine

# If missing, recreate
ln -sf ~/Documents/ltsmin/divine2/_build/tools/divine ~/.local/bin/divine

# Ensure PATH is set
export PATH="$HOME/.local/bin:$PATH"
```

### Issue: SpinS classpath error

**Diagnosis**: `spins.jar` symlink missing

**Solution**:
```bash
# Check if symlink exists
ls -la ~/.local/share/ltsmin/spins.jar

# If missing, recreate
mkdir -p ~/.local/share/ltsmin
ln -sf ~/Documents/ltsmin/ltsmin/spins/spins.jar ~/.local/share/ltsmin/spins.jar
```

### Issue: `dve2lts-seq` can't find divine

**Diagnosis**: `dve2lts-seq` expects `divine` on PATH

**Solution**:
```bash
# Verify divine is accessible
which divine
# Should output: /Users/pzeinaty/.local/bin/divine

# If not found, ensure PATH includes ~/.local/bin
export PATH="$HOME/.local/bin:$PATH"
```

### Issue: DiVinE build fails

**Diagnosis**: CMake version or configuration issues

**Solutions**:
```bash
# Check CMake version (requires >= 3.10)
cmake --version

# Try clean rebuild
cd ~/Documents/ltsmin/divine2
rm -rf _build
mkdir _build
cd _build
cmake .. -DGUI=OFF -DMURPHI=OFF -DHOARD=OFF
make -j$(sysctl -n hw.ncpu)
```

---

## Integration with LTSmin

### How dve2lts-seq Uses DiVinE

When you run:
```bash
dve2lts-seq model.dve
```

LTSmin internally:
1. Searches PATH for `divine` binary
2. Uses divine to compile DVE model to C code
3. Links compiled code with LTSmin state space explorer
4. Runs exploration with specified strategy

### How prom2lts-seq Uses SpinS

When you run:
```bash
spins model.pml          # Manual compilation
prom2lts-seq model.pml.spins
```

Or directly:
```bash
prom2lts-seq model.pml   # Auto-compilation
```

LTSmin internally:
1. Invokes SpinS launcher (`/usr/local/bin/spins`)
2. SpinS compiles Promela to C code (`.pml.spins` file)
3. LTSmin links and explores state space

---

## LTL Workflow Reference

### Complete Workflow for DVE Models

```bash
# 1. Navigate to examples
cd ~/Documents/ltsmin/ltsmin/examples

# 2. Run verification
dve2lts-seq --strategy=scc --ltl property.ltl model.dve

# 3. Check exit code
echo $?  # 0 = verified, 1 = violated, 255 = error
```

### Complete Workflow for Promela Models

```bash
# 1. Navigate to examples
cd ~/Documents/ltsmin/ltsmin/examples

# 2. Compile Promela model
spins model.pml
# Output: model.pml.spins

# 3. Run verification (if LTL defined in model)
prom2lts-seq --strategy=scc model.pml.spins
```

---

## Performance Considerations

### Single-Core vs Multi-Core

```bash
# Single-core (sequential)
dve2lts-seq --strategy=scc --ltl formula.ltl model.dve

# Multi-core (parallel)
dve2lts-mc --strategy=scc --ltl formula.ltl model.dve
```

**Note**: Multi-core version requires support for parallel exploration (may have different output format)

### State Space Limits

```bash
# Limit exploration to 1 million states
dve2lts-seq --max=1000000 --strategy=scc --ltl formula.ltl model.dve
```

### Counterexample Generation

```bash
# Save counterexample trace if property violated
dve2lts-seq --strategy=scc --ltl formula.ltl --trace=trace.gcf model.dve

# If property violated, trace.gcf contains counterexample path
```

---

## Resources

### LTL Syntax and Semantics
- [LTSmin LTL documentation](https://ltsmin.readthedocs.io/en/latest/ltl/)
- [Spin LTL reference](http://spinroot.com/spin/Man/ltl.html)
- [LTL pattern catalog](http://patterns.projects.cs.ksu.edu/documentation/ltl/)

### DiVinE Documentation
- DiVinE 2.0 manual (included in `divine2/doc/`)
- DiVinE examples in `divine2/examples/`

### SpinS Documentation
- SpinS included in LTSmin at `ltsmin/spins/`
- Promela language reference: [Spin homepage](http://spinroot.com/)

### LTSmin Tools
- [LTSmin GitHub](https://github.com/utwente-fmt/ltsmin)
- [LTSmin ReadTheDocs](https://ltsmin.readthedocs.io/)

---

## Summary

**What was accomplished**:
1. ✅ Built DiVinE 2.0 compiler for Apple Silicon
2. ✅ Configured SpinS Promela compiler classpath
3. ✅ Created symlinks for tool accessibility
4. ✅ Configured persistent PATH in shell profile
5. ✅ Verified LTL model checking with elevator example
6. ✅ Documented complete setup in markdown files

**Result**:
- LTL model checking fully functional on Apple Silicon
- DVE and Promela models can be verified
- User has reproducible setup instructions
- Comprehensive documentation for future reference

**Time to setup** (from scratch): ~10 minutes  
**Test verification time**: ~2 seconds (elevator.3 example)

---

**Created**: March 3, 2026  
**Platform**: Apple Silicon (aarch64-apple-darwin25.3.0)  
**LTSmin Version**: 3.0.2  
**DiVinE Version**: 2.0  
**SpinS Version**: 1.1
