#!/usr/bin/env bash

# BashDB Test Framework
# Common utilities for all test files

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
PROJECT_ROOT="$(
	cd "$SCRIPT_DIR/.."
	pwd
)"

# Source all required modules
source "$PROJECT_ROOT/src/utils/config.sh"
source "$PROJECT_ROOT/src/utils/colors.sh"
source "$PROJECT_ROOT/src/utils/utils.sh"
source "$PROJECT_ROOT/src/utils/validators.sh"
source "$PROJECT_ROOT/src/utils/formatters.sh"

source "$PROJECT_ROOT/src/core/schema_manager.sh"
source "$PROJECT_ROOT/src/core/database_manager.sh"
source "$PROJECT_ROOT/src/core/table_manager.sh"
source "$PROJECT_ROOT/src/core/record_manager.sh"

# Test counters
PASS=0
FAIL=0
CURRENT_TEST=""

# Generate unique test database name using PID
generate_test_db_name() {
	echo "test_db_$$_$(date +%s)"
}

# Setup test environment - MUST be called directly, not in $()
# Usage: setup_test_env "dbname" or setup_test_env (auto-generates name)
# Sets: TEST_DB_NAME, CURRENT_DB, CURRENT_DB_PATH
setup_test_env() {
	local db_name="${1:-test_db_$$_$(date +%s)}"
	mkdir -p "$DATA_DIR/$db_name"
	export CURRENT_DB="$db_name"
	export CURRENT_DB_PATH="$DATA_DIR/$db_name"
	# Store the name for cleanup
	export TEST_DB_NAME="$db_name"
}

# Cleanup test environment
cleanup_test_env() {
	local db_name="${1:-$TEST_DB_NAME}"
	if [[ -n "$db_name" && -d "$DATA_DIR/$db_name" ]]; then
		rm -rf "$DATA_DIR/$db_name"
	fi
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	export TEST_DB_NAME=""
}

# Cleanup all test databases (pattern: test_db_*)
cleanup_all_test_dbs() {
	rm -rf "$DATA_DIR"/test_db_* 2>/dev/null
	rm -rf "$DATA_DIR"/test_* 2>/dev/null
}

# Assert that command succeeded (exit code 0)
assert_ok() {
	local exit_code=$1
	local message="$2"
	if [[ $exit_code -eq 0 ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message (expected success, got exit code $exit_code)${Reset}"
		((FAIL++))
		return 1
	fi
}

# Assert that command failed (exit code != 0)
assert_fail() {
	local exit_code=$1
	local message="$2"
	if [[ $exit_code -ne 0 ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message (expected failure, got success)${Reset}"
		((FAIL++))
		return 1
	fi
}

# Assert two values are equal
assert_eq() {
	local expected="$1"
	local actual="$2"
	local message="$3"
	if [[ "$expected" == "$actual" ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message${Reset}"
		echo -e "${Red}  Expected: '$expected'${Reset}"
		echo -e "${Red}  Actual:   '$actual'${Reset}"
		((FAIL++))
		return 1
	fi
}

# Assert two values are not equal
assert_ne() {
	local not_expected="$1"
	local actual="$2"
	local message="$3"
	if [[ "$not_expected" != "$actual" ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message (expected different from '$not_expected')${Reset}"
		((FAIL++))
		return 1
	fi
}

# Assert string contains substring
assert_contains() {
	local haystack="$1"
	local needle="$2"
	local message="$3"
	if [[ "$haystack" == *"$needle"* ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message${Reset}"
		echo -e "${Red}  String does not contain: '$needle'${Reset}"
		((FAIL++))
		return 1
	fi
}

# Assert file exists
assert_file_exists() {
	local filepath="$1"
	local message="$2"
	if [[ -f "$filepath" ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message (file not found: $filepath)${Reset}"
		((FAIL++))
		return 1
	fi
}

# Assert file does not exist
assert_file_not_exists() {
	local filepath="$1"
	local message="$2"
	if [[ ! -f "$filepath" ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message (file exists: $filepath)${Reset}"
		((FAIL++))
		return 1
	fi
}

# Assert directory exists
assert_dir_exists() {
	local dirpath="$1"
	local message="$2"
	if [[ -d "$dirpath" ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message (directory not found: $dirpath)${Reset}"
		((FAIL++))
		return 1
	fi
}

# Assert directory does not exist
assert_dir_not_exists() {
	local dirpath="$1"
	local message="$2"
	if [[ ! -d "$dirpath" ]]; then
		echo -e "${Green}✓ PASS: $message${Reset}"
		((PASS++))
		return 0
	else
		echo -e "${Red}✗ FAIL: $message (directory exists: $dirpath)${Reset}"
		((FAIL++))
		return 1
	fi
}

# Start a test section
start_test_section() {
	local section_name="$1"
	echo ""
	echo -e "${Blue}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${Reset}"
	echo -e "${Blue}  $section_name${Reset}"
	echo -e "${Blue}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${Reset}"
}

# Print test summary
print_test_summary() {
	local test_name="${1:-Tests}"
	echo ""
	echo "═══════════════════════════════════════════════════════"
	echo "  $test_name Summary"
	echo "═══════════════════════════════════════════════════════"
	echo -e "  ${Green}Passed: $PASS${Reset}"
	echo -e "  ${Red}Failed: $FAIL${Reset}"
	echo "  Total:  $((PASS + FAIL))"
	echo "═══════════════════════════════════════════════════════"

	if [[ $FAIL -eq 0 ]]; then
		echo -e "${Green}All tests passed!${Reset}"
		return 0
	else
		echo -e "${Red}Some tests failed!${Reset}"
		return 1
	fi
}

# Reset counters (useful when running multiple test files)
reset_counters() {
	PASS=0
	FAIL=0
}
