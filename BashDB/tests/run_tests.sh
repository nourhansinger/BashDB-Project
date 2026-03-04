#!/usr/bin/env bash

# BashDB Test Runner
# Runs all test files and reports aggregate results

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
PROJECT_ROOT="$(
	cd "$SCRIPT_DIR/.."
	pwd
)"

# Colors
Red="\033[31m"
Green="\033[32m"
Yellow="\033[33m"
Blue="\033[34m"
Cyan="\033[36m"
Reset="\033[0m"

# Counters
TOTAL_PASS=0
TOTAL_FAIL=0
TESTS_RUN=0
TESTS_FAILED=0

# Test files in order of dependency
TEST_FILES=(
	"test_validators.sh"
	"test_database_manager.sh"
	"test_schema_manager.sh"
	"test_table_manager.sh"
	"test_record_manager.sh"
	"test_integration.sh"
	"test_edge_cases.sh"
	"test_empty_variable_arithmetic.sh"
)

echo ""
echo -e "${Blue}╔═══════════════════════════════════════════════════════════════╗${Reset}"
echo -e "${Blue}║                                                               ║${Reset}"
echo -e "${Blue}║               BashDB Comprehensive Test Suite                 ║${Reset}"
echo -e "${Blue}║                                                               ║${Reset}"
echo -e "${Blue}╚═══════════════════════════════════════════════════════════════╝${Reset}"
echo ""
echo -e "${Cyan}Project: ${Reset}$PROJECT_ROOT"
echo -e "${Cyan}Date:    ${Reset}$(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# Cleanup any leftover test databases
echo -e "${Yellow}Cleaning up any leftover test data...${Reset}"
rm -rf "$PROJECT_ROOT/data"/test_* 2>/dev/null
rm -rf "$PROJECT_ROOT/data"/integration_* 2>/dev/null
echo ""

# Run each test file
for test_file in "${TEST_FILES[@]}"; do
	test_path="$SCRIPT_DIR/$test_file"

	if [[ ! -f "$test_path" ]]; then
		echo -e "${Red}Warning: Test file not found: $test_file${Reset}"
		continue
	fi

	echo -e "${Blue}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${Reset}"
	echo -e "${Blue}Running: $test_file${Reset}"
	echo -e "${Blue}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${Reset}"

	# Run the test and capture output
	output=$(bash "$test_path" 2>&1)
	exit_code=$?

	# Display output
	echo "$output"

	# Extract pass/fail counts from output
	pass_count=$(echo "$output" | grep -o "Passed: [0-9]*" | grep -o "[0-9]*" | tail -1)
	fail_count=$(echo "$output" | grep -o "Failed: [0-9]*" | grep -o "[0-9]*" | tail -1)

	if [[ -n "$pass_count" ]]; then
		TOTAL_PASS=$((TOTAL_PASS + pass_count))
	fi

	if [[ -n "$fail_count" ]]; then
		TOTAL_FAIL=$((TOTAL_FAIL + fail_count))
	fi

	((TESTS_RUN++))

	if [[ $exit_code -ne 0 ]]; then
		((TESTS_FAILED++))
	fi

	echo ""
done

# Final cleanup
echo -e "${Yellow}Final cleanup...${Reset}"
rm -rf "$PROJECT_ROOT/data"/test_* 2>/dev/null
rm -rf "$PROJECT_ROOT/data"/integration_* 2>/dev/null
echo ""

# Summary
echo -e "${Blue}╔═══════════════════════════════════════════════════════════════╗${Reset}"
echo -e "${Blue}║                     FINAL TEST SUMMARY                        ║${Reset}"
echo -e "${Blue}╚═══════════════════════════════════════════════════════════════╝${Reset}"
echo ""
echo -e "  Test files run:    $TESTS_RUN"
echo -e "  Test files failed: $TESTS_FAILED"
echo ""
echo -e "  ${Green}Total assertions passed: $TOTAL_PASS${Reset}"
echo -e "  ${Red}Total assertions failed: $TOTAL_FAIL${Reset}"
echo -e "  Total assertions:        $((TOTAL_PASS + TOTAL_FAIL))"
echo ""

if [[ $TOTAL_FAIL -eq 0 && $TESTS_FAILED -eq 0 ]]; then
	echo -e "${Green}═══════════════════════════════════════════════════════════════${Reset}"
	echo -e "${Green}                    ✓ ALL TESTS PASSED!                        ${Reset}"
	echo -e "${Green}═══════════════════════════════════════════════════════════════${Reset}"
	exit 0
else
	echo -e "${Red}═══════════════════════════════════════════════════════════════${Reset}"
	echo -e "${Red}                    ✗ SOME TESTS FAILED                         ${Reset}"
	echo -e "${Red}═══════════════════════════════════════════════════════════════${Reset}"
	exit 1
fi
