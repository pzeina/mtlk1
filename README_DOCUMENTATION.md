# LTSmin Project - Documentation Overview

This directory contains documentation for installing and using LTSmin and Divine2 on Apple Silicon macOS, plus comprehensive epistemic model checking (LTLK) documentation.

---

## Setup & Installation

### 📘 [INSTALLATION_AND_USAGE.md](INSTALLATION_AND_USAGE.md)
Complete LTSmin installation, Divine2 & LTL setup, verification procedures, and troubleshooting for Apple Silicon.

### 🧪 [LTL_SETUP_SUMMARY.md](LTL_SETUP_SUMMARY.md)
Complete LTL model checking configuration with DiVinE, SpinS, and verification test results.

### 📋 [DIVINE2_CHANGES.md](DIVINE2_CHANGES.md)
Technical reference: all Divine2 compilation fixes with exact line numbers and before/after code.

### 🚀 [QUICK_REFERENCE.md](QUICK_REFERENCE.md)
Quick command syntax reference for LTSmin, LTL, and LTLK tools.

---

## LTLK Epistemic Model Checking

### ⭐ [LTLK_USER_GUIDE.md](LTLK_USER_GUIDE.md) — **Start here**

**Complete user-facing guide** with:
- What is LTLK (concepts, operators, formulas)
- 2-minute quick start
- Command-line reference with all options
- Common formula patterns (muddy children, Byzantine generals, dining philosophers, coordination)
- Testing & verification procedures
- Architecture overview (propositional vs temporal K-atoms)
- Advanced topics (custom observability, operator precedence, performance)
- Troubleshooting
- Workflow examples

**Audience:** End users, students, anyone running LTLK model checking

---

### 📖 [LTLK_TECHNICAL_DOCUMENTATION.md](LTLK_TECHNICAL_DOCUMENTATION.md) — **Deep-dive reference**

**18-section comprehensive reference** covering:
- Companion Büchi automaton construction & semantics for temporal K-atoms
- Enriched belief-state design (dead sentinel, expansion algorithm)
- Sequential ltl2ba reset rationale and implementation
- Product-state structure and state-vector layout
- Complete annotation of ~4,000 lines of code changes
- Worked examples and reproducibility guide
- Publication-quality explanations

**Audience:** Researchers, developers, anyone writing papers or presentations

---

### 📗 [LTLK_SESSION_SUMMARY.md](LTLK_SESSION_SUMMARY.md) — **Development history**

**Chronological development log** across 8 phases:
- Every design decision and its rationale
- All 6 bugs: description, root cause, fix, code snippet
- Verified test results (propositional + temporal K-atoms)
- Lines of code breakdown
- Key architectural decisions explained

**Audience:** Developers, researchers interested in implementation evolution

---

## What's New

### ✅ LTLK Epistemic Model Checker

**Status:** Fully operational and verified (12 March 2026)

**Operators:** `K0`–`K9` (agent knows), `E` (everyone knows), `C` (common knowledge), `D` (distributed knowledge), combined with LTL temporal operators (G, F, X, U, R).

**Quick test:**
```bash
export PATH="$HOME/.local/bin:/Users/pzeinaty/Documents/ltsmin/divine2/_build/tools:$PATH"
cd ~/Documents/ltsmin/ltsmin/examples
# Propositional K-atoms
dve2lts-seq --ltlk 'K0(P1=="wait_1")' --ltlk-agents=2 simple_ltlk.dve
# Temporal K-atoms (companion automaton, Phase 7)
dve2lts-seq --ltlk 'K0(<> false)' --ltlk-agents=2 simple_ltlk.dve
```

**Documentation:**
- **Users:** Open [LTLK_USER_GUIDE.md](LTLK_USER_GUIDE.md)
- **Researchers:** See [LTLK_TECHNICAL_DOCUMENTATION.md](LTLK_TECHNICAL_DOCUMENTATION.md)
- **History:** Read [LTLK_SESSION_SUMMARY.md](LTLK_SESSION_SUMMARY.md)

---

## Platform

- **OS**: macOS (Apple Silicon / ARM64)
- **Arch**: aarch64-apple-darwin
- **Compiler**: Apple clang (7.0 or later)
- **CMake**: 3.10 or later
- **Date Tested**: 12 March 2026

---

## Troubleshooting

For issues specific to:
- **LTSmin installation & build**: See [INSTALLATION_AND_USAGE.md](INSTALLATION_AND_USAGE.md)
- **Divine2 compilation**: Check [DIVINE2_CHANGES.md](DIVINE2_CHANGES.md)
- **LTLK model checking**: Refer to [LTLK_USER_GUIDE.md](LTLK_USER_GUIDE.md) troubleshooting section
