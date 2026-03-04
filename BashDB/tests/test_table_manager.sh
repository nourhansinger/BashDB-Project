#!/usr/bin/env bash

# Test Table Manager
# Tests for create_table, list_tables, drop_table, table_exists, get_schema

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
source "$SCRIPT_DIR/test_framework.sh"

shopt -s extglob

# Setup test database
setup() {
	setup_test_env "test_tblmgr_$$"
}

# Cleanup
cleanup() {
	cleanup_test_env
}

# ============================================================================
# create_table Tests
# ============================================================================
test_create_table() {
	start_test_section "create_table Tests"
	setup

	# Create valid table
	create_table "employees" "id" "id:int" "name:string" "age:int" >/dev/null 2>&1
	assert_ok $? "Create valid table"
	assert_file_exists "$CURRENT_DB_PATH/employees${META_EXT}" "Meta file created"
	assert_file_exists "$CURRENT_DB_PATH/employees${DATA_EXT}" "Data file created"

	# Verify metadata content
	local meta_content=$(cat "$CURRENT_DB_PATH/employees${META_EXT}")
	assert_contains "$meta_content" "Primary Key: id" "Metadata contains PK"
	assert_contains "$meta_content" "COLUMNS=3" "Metadata contains column count"
	assert_contains "$meta_content" "COL_1_NAME=id" "Metadata contains column 1 name"
	assert_contains "$meta_content" "COL_1_TYPE=int" "Metadata contains column 1 type"
	assert_contains "$meta_content" "COL_1_PK=true" "Metadata marks PK column"
	assert_contains "$meta_content" "COL_2_NAME=name" "Metadata contains column 2"
	assert_contains "$meta_content" "COL_3_NAME=age" "Metadata contains column 3"

	# Create duplicate table
	create_table "employees" "id" "id:int" >/dev/null 2>&1
	assert_fail $? "Reject duplicate table creation"

	# Invalid table name
	create_table "" "id" "id:int" >/dev/null 2>&1
	assert_fail $? "Reject empty table name"

	create_table "123table" "id" "id:int" >/dev/null 2>&1
	assert_fail $? "Reject table name starting with number"

	create_table "bad@table" "id" "id:int" >/dev/null 2>&1
	assert_fail $? "Reject table name with special characters"

	# Create table with single column
	create_table "simple" "key" "key:string" >/dev/null 2>&1
	assert_ok $? "Create table with single column"

	# Create table with many columns
	create_table "complex" "id" "id:int" "col1:string" "col2:int" "col3:string" "col4:int" >/dev/null 2>&1
	assert_ok $? "Create table with many columns"

	cleanup

	# Test without connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	create_table "noconn" "id" "id:int" >/dev/null 2>&1
	assert_fail $? "Reject create_table without connection"
}

# ============================================================================
# list_tables Tests
# ============================================================================
test_list_tables() {
	start_test_section "list_tables Tests"
	setup

	# Empty database
	local result=$(list_tables 2>/dev/null)
	assert_contains "$result" "No tables" "Show message when no tables"

	# Create some tables
	create_table "table1" "id" "id:int" >/dev/null 2>&1
	create_table "table2" "key" "key:string" >/dev/null 2>&1
	create_table "table3" "pk" "pk:int" "data:string" >/dev/null 2>&1

	result=$(list_tables 2>/dev/null)
	assert_contains "$result" "table1" "List contains table1"
	assert_contains "$result" "table2" "List contains table2"
	assert_contains "$result" "table3" "List contains table3"

	# Should not show .meta or .data extensions
	if [[ "$result" != *".meta"* && "$result" != *".data"* ]]; then
		echo -e "${Green}✓ PASS: File extensions hidden from list${Reset}"
		((PASS++))
	else
		echo -e "${Red}✗ FAIL: File extensions visible in list${Reset}"
		((FAIL++))
	fi

	cleanup

	# Without connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	list_tables >/dev/null 2>&1
	assert_fail $? "list_tables fails without connection"
}

# ============================================================================
# drop_table Tests
# ============================================================================
test_drop_table() {
	start_test_section "drop_table Tests"
	setup

	# Create and drop a table
	create_table "todrop" "id" "id:int" "name:string" >/dev/null 2>&1

	drop_table "todrop" >/dev/null 2>&1
	assert_ok $? "Drop existing table"
	assert_file_not_exists "$CURRENT_DB_PATH/todrop${META_EXT}" "Meta file removed"
	assert_file_not_exists "$CURRENT_DB_PATH/todrop${DATA_EXT}" "Data file removed"

	# Drop nonexistent table
	drop_table "nonexistent" >/dev/null 2>&1
	assert_fail $? "Reject dropping nonexistent table"

	# Drop with invalid name
	drop_table "" >/dev/null 2>&1
	assert_fail $? "Reject dropping with empty name"

	drop_table "123invalid" >/dev/null 2>&1
	assert_fail $? "Reject dropping with invalid name"

	cleanup

	# Without connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	drop_table "sometable" >/dev/null 2>&1
	assert_fail $? "drop_table fails without connection"
}

# ============================================================================
# table_exists Tests
# ============================================================================
test_table_exists() {
	start_test_section "table_exists Tests"
	setup

	# Create a table
	create_table "exists_test" "id" "id:int" >/dev/null 2>&1

	table_exists "exists_test"
	assert_ok $? "table_exists returns true for existing table"

	table_exists "not_exists"
	assert_fail $? "table_exists returns false for nonexistent table"

	cleanup

	# Without connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	table_exists "sometable"
	assert_fail $? "table_exists returns false without connection"
}

# ============================================================================
# get_schema Tests
# ============================================================================
test_get_schema() {
	start_test_section "get_schema Tests"
	setup

	# Create a table
	create_table "schema_test" "id" "id:int" "name:string" "score:int" >/dev/null 2>&1

	local schema=$(get_schema "schema_test" 2>/dev/null)
	assert_ok $? "get_schema succeeds for existing table"
	assert_contains "$schema" "Columns: 3" "Schema shows column count"
	assert_contains "$schema" "id (int)" "Schema shows id column"
	assert_contains "$schema" "[PK]" "Schema shows PK marker"
	assert_contains "$schema" "name (string)" "Schema shows name column"
	assert_contains "$schema" "score (int)" "Schema shows score column"

	# Nonexistent table
	get_schema "nonexistent" >/dev/null 2>&1
	assert_fail $? "get_schema fails for nonexistent table"

	cleanup
}

# ============================================================================
# get_meta_path / get_data_path Tests
# ============================================================================
test_path_helpers() {
	start_test_section "Path Helper Tests"
	setup

	local meta_path=$(get_meta_path "testtable")
	local data_path=$(get_data_path "testtable")

	assert_eq "$CURRENT_DB_PATH/testtable${META_EXT}" "$meta_path" "get_meta_path returns correct path"
	assert_eq "$CURRENT_DB_PATH/testtable${DATA_EXT}" "$data_path" "get_data_path returns correct path"

	cleanup
}

# ============================================================================
# Run All Tests
# ============================================================================
main() {
	echo ""
	echo "╔══════════════════════════════════════════════════════════╗"
	echo "║           BashDB Table Manager Tests                     ║"
	echo "╚══════════════════════════════════════════════════════════╝"

	test_create_table
	test_list_tables
	test_drop_table
	test_table_exists
	test_get_schema
	test_path_helpers

	cleanup
	print_test_summary "Table Manager Tests"
	exit $?
}

main "$@"
