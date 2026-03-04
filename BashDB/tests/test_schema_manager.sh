#!/usr/bin/env bash

# Test Schema Manager
# Tests for get_pk, get_column_index, get_column_type

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
source "$SCRIPT_DIR/test_framework.sh"

shopt -s extglob

# Setup test database with a sample table
setup() {
	setup_test_env "test_schema_$$"
	create_table "users" "id" "id:int" "name:string" "email:string" "age:int" >/dev/null 2>&1
}

# Cleanup
cleanup() {
	cleanup_test_env
}

# ============================================================================
# get_pk Tests
# ============================================================================
test_get_pk() {
	start_test_section "get_pk Tests"
	setup

	local pk=$(get_pk "users")
	assert_eq "id" "$pk" "Primary key is 'id'"

	# Create another table with different PK
	create_table "products" "sku" "sku:string" "price:int" >/dev/null 2>&1
	pk=$(get_pk "products")
	assert_eq "sku" "$pk" "Primary key is 'sku' for products table"

	cleanup
}

# ============================================================================
# get_column_index Tests
# ============================================================================
test_get_column_index() {
	start_test_section "get_column_index Tests"
	setup

	local idx=""

	# Existing columns
	idx=$(get_column_index "users" "id")
	assert_eq "1" "$idx" "Column 'id' has index 1"

	idx=$(get_column_index "users" "name")
	assert_eq "2" "$idx" "Column 'name' has index 2"

	idx=$(get_column_index "users" "email")
	assert_eq "3" "$idx" "Column 'email' has index 3"

	idx=$(get_column_index "users" "age")
	assert_eq "4" "$idx" "Column 'age' has index 4"

	# Nonexistent column
	idx=$(get_column_index "users" "nonexistent")
	assert_eq "0" "$idx" "Nonexistent column returns index 0"

	idx=$(get_column_index "users" "")
	assert_eq "0" "$idx" "Empty column name returns index 0"

	cleanup
}

# ============================================================================
# get_column_type Tests
# ============================================================================
test_get_column_type() {
	start_test_section "get_column_type Tests"
	setup

	local col_type=""

	col_type=$(get_column_type "users" "id")
	assert_eq "int" "$col_type" "Column 'id' type is 'int'"

	col_type=$(get_column_type "users" "name")
	assert_eq "string" "$col_type" "Column 'name' type is 'string'"

	col_type=$(get_column_type "users" "email")
	assert_eq "string" "$col_type" "Column 'email' type is 'string'"

	col_type=$(get_column_type "users" "age")
	assert_eq "int" "$col_type" "Column 'age' type is 'int'"

	# Nonexistent column
	col_type=$(get_column_type "users" "nonexistent")
	assert_eq "" "$col_type" "Nonexistent column returns empty type"

	cleanup
}

# ============================================================================
# Run All Tests
# ============================================================================
main() {
	echo ""
	echo "╔══════════════════════════════════════════════════════════╗"
	echo "║           BashDB Schema Manager Tests                    ║"
	echo "╚══════════════════════════════════════════════════════════╝"

	test_get_pk
	test_get_column_index
	test_get_column_type

	cleanup
	print_test_summary "Schema Manager Tests"
	exit $?
}

main "$@"
