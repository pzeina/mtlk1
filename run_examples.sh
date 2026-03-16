#!/bin/bash
# Quick test script for LTSmin examples
# This demonstrates the main functionality of LTSmin tools

set -e  # Exit on error

# Ensure ltsmin tools are in PATH
export PATH="$HOME/.local/bin:$PATH"

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="/tmp/ltsmin_demo"

# Create working directory
mkdir -p "$WORK_DIR"

echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}LTSmin Quick Examples - Apple Silicon${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""

# Check if ltsmin tools are available
if ! command -v ltsmin-compare &> /dev/null; then
    echo -e "${YELLOW}WARNING: ltsmin tools not found in PATH${NC}"
    echo "Make sure to run: export PATH=\"\$HOME/.local/bin:\$PATH\""
    exit 1
fi

echo -e "${GREEN}✓${NC} LTSmin tools found in PATH"
echo ""

# Example 1: Copy/Convert
echo -e "${BLUE}Example 1: Convert an LTS File${NC}"
echo "─────────────────────────────────────────────────────────────"
echo "Input: examples/simple_lts.aut (3-state system)"
echo ""

ltsmin-convert --copy "$SCRIPT_DIR/examples/simple_lts.aut" "$WORK_DIR/simple_copy.aut"
echo -e "${GREEN}✓ Converted to: $WORK_DIR/simple_copy.aut${NC}"
echo ""

# Example 2: Compare files
echo -e "${BLUE}Example 2: Compare Two LTS Files${NC}"
echo "─────────────────────────────────────────────────────────────"
echo "Comparing: original vs. converted (should be equivalent)"
echo ""

if ltsmin-compare --strong "$SCRIPT_DIR/examples/simple_lts.aut" "$WORK_DIR/simple_copy.aut"; then
    echo -e "${GREEN}✓ Files are STRONGLY BISIMILAR${NC}"
else
    echo -e "${YELLOW}Files are NOT equivalent${NC}"
fi
echo ""

# Example 3: Compare different files
echo -e "${BLUE}Example 3: Compare Different Systems${NC}"
echo "─────────────────────────────────────────────────────────────"
echo "Comparing: 3-state vs. 4-state systems (should NOT match)"
echo ""

if ltsmin-compare --strong "$SCRIPT_DIR/examples/simple_lts.aut" "$SCRIPT_DIR/examples/four_state_lts.aut" 2>&1 | grep -q "not equivalent\|differ"; then
    echo -e "${GREEN}✓ Systems are correctly identified as DIFFERENT${NC}"
elif ! ltsmin-compare --strong "$SCRIPT_DIR/examples/simple_lts.aut" "$SCRIPT_DIR/examples/four_state_lts.aut" 2>/dev/null; then
    echo -e "${GREEN}✓ Systems are correctly identified as DIFFERENT (non-zero exit)${NC}"
else
    echo -e "${YELLOW}Comparison completed${NC}"
fi
echo ""

# Example 4: Process four-state system
echo -e "${BLUE}Example 4: Convert Four-State System${NC}"
echo "─────────────────────────────────────────────────────────────"
echo "Input: examples/four_state_lts.aut (4-state system)"
echo ""

ltsmin-convert --copy "$SCRIPT_DIR/examples/four_state_lts.aut" "$WORK_DIR/four_copy.aut"
echo -e "${GREEN}✓ Converted to: $WORK_DIR/four_copy.aut${NC}"
echo ""

# Example 5: Information about files
echo -e "${BLUE}Example 5: File Information${NC}"
echo "─────────────────────────────────────────────────────────────"
echo "Original files:"
echo ""
echo "simple_lts.aut:"
head -1 "$SCRIPT_DIR/examples/simple_lts.aut"
echo ""
echo "four_state_lts.aut:"
head -1 "$SCRIPT_DIR/examples/four_state_lts.aut"
echo ""

# Example 6: Create and test custom file
echo -e "${BLUE}Example 6: Create and Test Custom LTS${NC}"
echo "─────────────────────────────────────────────────────────────"
cat > "$WORK_DIR/custom_lts.aut" << 'EOF'
des(0,3,2)
(0,"start",1)
(1,"process",0)
(1,"end",1)
EOF

echo "Created custom file: $WORK_DIR/custom_lts.aut"
echo ""
cat "$WORK_DIR/custom_lts.aut"
echo ""

ltsmin-convert --copy "$WORK_DIR/custom_lts.aut" "$WORK_DIR/custom_copy.aut"
echo -e "${GREEN}✓ Converted custom LTS${NC}"
echo ""

# Summary
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}Summary${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo "Working directory: $WORK_DIR"
echo ""
echo "Files created:"
ls -lh "$WORK_DIR" | tail -n +2 | awk '{print "  - " $9 " (" $5 ")"}'
echo ""
echo -e "${GREEN}✓ All examples completed successfully!${NC}"
echo ""
echo "For more tool options, run:"
echo "  ltsmin-compare --help"
echo "  ltsmin-convert --help"
echo "  ltsmin-reduce --help"
echo ""
echo "Documentation: https://ltsmin.readthedocs.io/"
