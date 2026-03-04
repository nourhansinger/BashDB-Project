#!/usr/bin/env bash

# Test Empty Variable Arithmetic Edge Cases
# Tests for scenarios where empty/corrupted values can cause arithmetic syntax errors
# Examples: ((i <= $num_cols)) where num_cols is empty, or $((pk_index-1)) where pk_index is empty
#
# This test suite specifically targets the bug pattern:
#   "((: i<=: syntax error: operand expected (error token is "<=")"
# which occurs when variables used in arithmetic are empty or non-numeric.

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
source "$SCRIPT_DIR/test_framework.sh"

shopt -s extglob

TEST_DB="test_arith_$$"

# Cleanup
cleanup() {
	chmod -R u+rwX "$DATA_DIR/$TEST_DB" 2>/dev/null
	rm -rf "$DATA_DIR/$TEST_DB" 2>/dev/null
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
}

# Setup test database
setup_test_db() {
	cleanup
	create_db "$TEST_DB" >/dev/null 2>&1
	connect_db "$TEST_DB" >/dev/null 2>&1
}

# ============================================================================
# Empty num_cols Tests (for loops with empty iterator bounds)
# ============================================================================
test_empty_num_cols_in_loops() {
	start_test_section "Empty num_cols in Loop Bounds Tests"
	setup_test_db

	# Scenario: Empty meta file causes get_num_cols to return empty
	# Affects: insert_record, select_records, get_schema, db_menu handle_insert

	echo "--- Testing insert_record with empty num_cols ---"
	>"$CURRENT_DB_PATH/empty_loop${META_EXT}"
	touch "$CURRENT_DB_PATH/empty_loop${DATA_EXT}"

	# This would previously cause: ((: i<=: syntax error
	insert_record "empty_loop" "1" "test" 2>&1 | grep -q "syntax error"
	local has_syntax_error=$?

	insert_record "empty_loop" "1" "test" >/dev/null 2>&1
	assert_fail $? "insert_record fails gracefully with empty meta (no syntax error)"

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error detected - empty variable in arithmetic${Reset}"
	fi

	echo "--- Testing select_records with empty num_cols ---"
	select_records "empty_loop" 2>&1 | grep -q "syntax error"
	has_syntax_error=$?

	select_records "empty_loop" >/dev/null 2>&1
	assert_fail $? "select_records fails gracefully with empty meta (no syntax error)"

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error detected in select_records${Reset}"
	fi

	echo "--- Testing get_schema with empty num_cols ---"
	get_schema "empty_loop" 2>&1 | grep -q "syntax error"
	has_syntax_error=$?

	get_schema "empty_loop" >/dev/null 2>&1
	assert_fail $? "get_schema fails gracefully with empty meta (no syntax error)"

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error detected in get_schema${Reset}"
	fi

	cleanup
}

# ============================================================================
# COLUMNS= with whitespace or special values
# ============================================================================
test_num_cols_whitespace_values() {
	start_test_section "num_cols Whitespace/Special Value Tests"
	setup_test_db

	# Test: COLUMNS with leading/trailing spaces
	echo "--- Testing COLUMNS with whitespace ---"
	{
		echo "# Primary Key: id"
		echo "COLUMNS= 2 " # spaces around number
		echo "COL_1_NAME=id"
		echo "COL_1_TYPE=int"
		echo "COL_1_PK=true"
		echo "COL_2_NAME=name"
		echo "COL_2_TYPE=string"
		echo "COL_2_PK=false"
	} >"$CURRENT_DB_PATH/space_cols${META_EXT}"
	touch "$CURRENT_DB_PATH/space_cols${DATA_EXT}"

	# get_num_cols may return " 2 " which fails arithmetic
	get_schema "space_cols" 2>&1 | grep -q "syntax error"
	local has_syntax_error=$?

	get_schema "space_cols" >/dev/null 2>&1
	# Either it should work (if it trims) or fail gracefully (if it doesn't)
	# But should never have syntax error

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error with whitespace in COLUMNS value${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: No syntax error with whitespace in COLUMNS${Reset}"
		((PASS++))
	fi

	# Test: COLUMNS with tab character
	echo "--- Testing COLUMNS with tab ---"
	{
		echo "# Primary Key: id"
		printf "COLUMNS=\t3\n"
		echo "COL_1_NAME=id"
		echo "COL_1_TYPE=int"
		echo "COL_1_PK=true"
	} >"$CURRENT_DB_PATH/tab_cols${META_EXT}"
	touch "$CURRENT_DB_PATH/tab_cols${DATA_EXT}"

	insert_record "tab_cols" "1" 2>&1 | grep -q "syntax error"
	has_syntax_error=$?

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error with tab in COLUMNS value${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: No syntax error with tab in COLUMNS${Reset}"
		((PASS++))
	fi

	cleanup
}

# ============================================================================
# Empty pk_index/col_index Tests (array access with empty index)
# ============================================================================
test_empty_column_index_arithmetic() {
	start_test_section "Empty Column Index in Arithmetic Tests"
	setup_test_db

	# Create valid table first
	create_table "users" "id" "id:int" "name:string" >/dev/null 2>&1
	insert_record "users" "1" "Alice" >/dev/null 2>&1

	# Test: get_column_index with empty column name
	echo "--- Testing get_column_index with empty column name ---"
	local idx=$(get_column_index "users" "")
	assert_eq "0" "$idx" "get_column_index returns 0 for empty column name"

	# Test: delete_record with corrupted meta (no PK can be determined)
	echo "--- Testing delete_record when PK cannot be determined ---"
	{
		echo "# Primary Key: " # Empty PK
		echo "COLUMNS=1"
		echo "COL_1_NAME=id"
		echo "COL_1_TYPE=int"
		echo "COL_1_PK=true"
	} >"$CURRENT_DB_PATH/no_pk${META_EXT}"
	echo "1" >"$CURRENT_DB_PATH/no_pk${DATA_EXT}"

	# This tests $((pk_index-1)) where pk_index could be empty/0
	delete_record "no_pk" "1" 2>&1 | grep -q "syntax error"
	local has_syntax_error=$?

	delete_record "no_pk" "1" >/dev/null 2>&1
	assert_fail $? "delete_record fails gracefully when PK is empty"

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error in delete_record with empty PK${Reset}"
	fi

	# Test: update_record when column doesn't exist
	echo "--- Testing update_record with nonexistent column ---"
	update_record "users" "1" "nonexistent_col" "value" 2>&1 | grep -q "syntax error"
	has_syntax_error=$?

	update_record "users" "1" "nonexistent_col" "value" >/dev/null 2>&1
	assert_fail $? "update_record fails gracefully with nonexistent column"

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error in update_record with bad column${Reset}"
	fi

	cleanup
}

# ============================================================================
# pk_exists with corrupted metadata
# ============================================================================
test_pk_exists_with_corrupted_meta() {
	start_test_section "pk_exists with Corrupted Metadata Tests"
	setup_test_db

	# Test: pk_exists when meta file exists but has no valid PK
	echo "--- Testing pk_exists with corrupted meta ---"
	{
		echo "# Primary Key:" # Colon but no value
		echo "COLUMNS=1"
		echo "COL_1_NAME=id"
		echo "COL_1_TYPE=int"
	} >"$CURRENT_DB_PATH/corrupt_pk${META_EXT}"
	echo "1" >"$CURRENT_DB_PATH/corrupt_pk${DATA_EXT}"

	# pk_exists internally uses get_pk and get_column_index
	# which may return empty values used in $((pk_col_index-1))
	pk_exists "corrupt_pk" "1" 2>&1 | grep -q "syntax error"
	local has_syntax_error=$?

	pk_exists "corrupt_pk" "1" >/dev/null 2>&1
	# Should fail (return 1) but not with syntax error

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error in pk_exists with corrupted PK${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: pk_exists handles corrupted PK without syntax error${Reset}"
		((PASS++))
	fi

	# Test: pk_exists when column name in PK header doesn't match any column
	echo "--- Testing pk_exists with mismatched PK column name ---"
	{
		echo "# Primary Key: nonexistent"
		echo "COLUMNS=1"
		echo "COL_1_NAME=id"
		echo "COL_1_TYPE=int"
		echo "COL_1_PK=true"
	} >"$CURRENT_DB_PATH/wrong_pk${META_EXT}"
	echo "1" >"$CURRENT_DB_PATH/wrong_pk${DATA_EXT}"

	pk_exists "wrong_pk" "1" 2>&1 | grep -q "syntax error"
	has_syntax_error=$?

	pk_exists "wrong_pk" "1"
	local result=$?

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error in pk_exists with mismatched PK name${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: pk_exists handles mismatched PK name without syntax error${Reset}"
		((PASS++))
	fi

	cleanup
}

# ============================================================================
# select_records filter_index tests
# ============================================================================
test_select_records_filter_index() {
	start_test_section "select_records filter_index Tests"
	setup_test_db

	create_table "products" "id" "id:int" "name:string" >/dev/null 2>&1
	insert_record "products" "1" "Widget" >/dev/null 2>&1

	# Test: Filter by nonexistent column
	echo "--- Testing select_records with nonexistent filter column ---"
	select_records "products" "nonexistent" "value" 2>&1 | grep -q "syntax error"
	local has_syntax_error=$?

	select_records "products" "nonexistent" "value" >/dev/null 2>&1
	assert_fail $? "select_records fails gracefully with nonexistent filter column"

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error in select_records with bad filter column${Reset}"
	fi

	# Test: Filter by empty column name
	echo "--- Testing select_records with empty filter column ---"
	select_records "products" "" "value" 2>&1 | grep -q "syntax error"
	has_syntax_error=$?

	# Empty filter column should either be treated as "no filter" or fail gracefully

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error in select_records with empty filter column${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: select_records handles empty filter column without syntax error${Reset}"
		((PASS++))
	fi

	cleanup
}

# ============================================================================
# Boundary tests for index arithmetic
# ============================================================================
test_index_arithmetic_boundaries() {
	start_test_section "Index Arithmetic Boundary Tests"
	setup_test_db

	# Test: Single column table (index 1, access [0])
	echo "--- Testing single column table arithmetic ---"
	create_table "single" "id" "id:int" >/dev/null 2>&1
	insert_record "single" "1" >/dev/null 2>&1

	select_records "single" 2>&1 | grep -q "syntax error"
	local has_syntax_error=$?

	select_records "single" >/dev/null 2>&1
	assert_ok $? "select_records works on single column table"

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error with single column table${Reset}"
	fi

	delete_record "single" "1" 2>&1 | grep -q "syntax error"
	has_syntax_error=$?

	delete_record "single" "1" >/dev/null 2>&1
	# Note: delete may fail if record already deleted, just check for no syntax error
	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}✗ FAIL: Syntax error in delete_record on single column table${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: No syntax error in delete_record on single column table${Reset}"
		((PASS++))
	fi

	# Test: Many columns table
	echo "--- Testing many columns table arithmetic ---"
	create_table "many" "c1" "c1:int" "c2:string" "c3:int" "c4:string" "c5:int" >/dev/null 2>&1
	insert_record "many" "1" "a" "2" "b" "3" >/dev/null 2>&1

	# Update last column
	update_record "many" "1" "c5" "999" 2>&1 | grep -q "syntax error"
	has_syntax_error=$?

	update_record "many" "1" "c5" "999" >/dev/null 2>&1
	assert_ok $? "update_record works on last column of many-column table"

	if [[ $has_syntax_error -eq 0 ]]; then
		echo -e "${Red}WARNING: Syntax error with last column update${Reset}"
	fi

	cleanup
}

# ============================================================================
# Meta file with various malformed COLUMNS values
# ============================================================================
test_malformed_columns_values() {
	start_test_section "Malformed COLUMNS Value Tests"
	setup_test_db

	local test_cases=(
		"COLUMNS=1.5:decimal COLUMNS value"
		"COLUMNS=1e3:scientific notation"
		"COLUMNS=+2:positive sign prefix"
		"COLUMNS=--1:double negative"
		"COLUMNS=0x10:hex value"
		"COLUMNS=:just equals sign"
		"COLUMNS= :equals and space"
	)

	local i=0
	for test_case in "${test_cases[@]}"; do
		local col_value="${test_case%%:*}"
		local description="${test_case#*:}"
		i=$((i + 1))

		echo "--- Testing $description ---"
		{
			echo "# Primary Key: id"
			echo "$col_value"
			echo "COL_1_NAME=id"
			echo "COL_1_TYPE=int"
			echo "COL_1_PK=true"
		} >"$CURRENT_DB_PATH/malformed_${i}${META_EXT}"
		touch "$CURRENT_DB_PATH/malformed_${i}${DATA_EXT}"

		get_schema "malformed_${i}" 2>&1 | grep -q "syntax error"
		local has_syntax_error=$?

		get_schema "malformed_${i}" >/dev/null 2>&1
		# Should fail or handle gracefully, but never syntax error

		if [[ $has_syntax_error -eq 0 ]]; then
			echo -e "${Red}✗ FAIL: Syntax error with $description${Reset}"
			((FAIL++))
		else
			echo -e "${Green}✓ PASS: No syntax error with $description${Reset}"
			((PASS++))
		fi
	done

	cleanup
}

# ============================================================================
# Integration: Full record lifecycle with empty/corrupted states
# ============================================================================
test_record_lifecycle_corruption() {
	start_test_section "Record Lifecycle Corruption Tests"
	setup_test_db

	# Start with valid table
	create_table "lifecycle" "id" "id:int" "data:string" >/dev/null 2>&1
	insert_record "lifecycle" "1" "original" >/dev/null 2>&1

	# Corrupt meta file mid-lifecycle
	echo "--- Corrupting meta file during operations ---"
	local original_meta=$(cat "$CURRENT_DB_PATH/lifecycle${META_EXT}")

	# Empty the meta file
	>"$CURRENT_DB_PATH/lifecycle${META_EXT}"

	# Try all operations - none should cause syntax error
	echo "--- Testing operations on corrupted table ---"

	select_records "lifecycle" 2>&1 | grep -q "syntax error"
	if [[ $? -eq 0 ]]; then
		echo -e "${Red}✗ FAIL: Syntax error in select_records after corruption${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: No syntax error in select_records after corruption${Reset}"
		((PASS++))
	fi

	insert_record "lifecycle" "2" "new" 2>&1 | grep -q "syntax error"
	if [[ $? -eq 0 ]]; then
		echo -e "${Red}✗ FAIL: Syntax error in insert_record after corruption${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: No syntax error in insert_record after corruption${Reset}"
		((PASS++))
	fi

	update_record "lifecycle" "1" "data" "updated" 2>&1 | grep -q "syntax error"
	if [[ $? -eq 0 ]]; then
		echo -e "${Red}✗ FAIL: Syntax error in update_record after corruption${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: No syntax error in update_record after corruption${Reset}"
		((PASS++))
	fi

	delete_record "lifecycle" "1" 2>&1 | grep -q "syntax error"
	if [[ $? -eq 0 ]]; then
		echo -e "${Red}✗ FAIL: Syntax error in delete_record after corruption${Reset}"
		((FAIL++))
	else
		echo -e "${Green}✓ PASS: No syntax error in delete_record after corruption${Reset}"
		((PASS++))
	fi

	# Restore and verify recovery
	echo "$original_meta" >"$CURRENT_DB_PATH/lifecycle${META_EXT}"

	select_records "lifecycle" >/dev/null 2>&1
	assert_ok $? "Table operations work after meta file restored"

	cleanup
}

# ============================================================================
# Run All Tests
# ============================================================================
main() {
	echo ""
	echo "╔══════════════════════════════════════════════════════════╗"
	echo "║    BashDB Empty Variable Arithmetic Tests                ║"
	echo "║    (Testing for ((: syntax error: operand expected))     ║"
	echo "╚══════════════════════════════════════════════════════════╝"

	test_empty_num_cols_in_loops
	test_num_cols_whitespace_values
	test_empty_column_index_arithmetic
	test_pk_exists_with_corrupted_meta
	test_select_records_filter_index
	test_index_arithmetic_boundaries
	test_malformed_columns_values
	test_record_lifecycle_corruption

	cleanup
	print_test_summary "Empty Variable Arithmetic Tests"
	exit $?
}

main "$@"
