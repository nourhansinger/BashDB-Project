#!/usr/bin/env bash

# Integration Tests
# Full workflow tests: create DB → create table → CRUD records → cleanup

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
source "$SCRIPT_DIR/test_framework.sh"

shopt -s extglob

TEST_DB="integration_test_$$"

# Cleanup
cleanup() {
	rm -rf "$DATA_DIR/$TEST_DB" 2>/dev/null
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
}

# ============================================================================
# Full Workflow Test
# ============================================================================
test_full_workflow() {
	start_test_section "Full Workflow Integration Test"
	cleanup

	echo "Step 1: Create database"
	create_db "$TEST_DB" >/dev/null 2>&1
	assert_ok $? "Create database"
	assert_dir_exists "$DATA_DIR/$TEST_DB" "Database directory exists"

	echo ""
	echo "Step 2: Connect to database"
	connect_db "$TEST_DB" >/dev/null 2>&1
	assert_ok $? "Connect to database"
	assert_eq "$TEST_DB" "$CURRENT_DB" "CURRENT_DB set correctly"

	echo ""
	echo "Step 3: Create table"
	create_table "users" "id" "id:int" "username:string" "email:string" "score:int" >/dev/null 2>&1
	assert_ok $? "Create users table"
	assert_file_exists "$CURRENT_DB_PATH/users${META_EXT}" "Users meta file exists"
	assert_file_exists "$CURRENT_DB_PATH/users${DATA_EXT}" "Users data file exists"

	echo ""
	echo "Step 4: Insert multiple records"
	insert_record "users" "1" "alice" "alice@example.com" "100" >/dev/null 2>&1
	assert_ok $? "Insert user 1 (alice)"

	insert_record "users" "2" "bob" "bob@example.com" "85" >/dev/null 2>&1
	assert_ok $? "Insert user 2 (bob)"

	insert_record "users" "3" "charlie" "charlie@example.com" "92" >/dev/null 2>&1
	assert_ok $? "Insert user 3 (charlie)"

	insert_record "users" "4" "diana" "diana@example.com" "100" >/dev/null 2>&1
	assert_ok $? "Insert user 4 (diana)"

	echo ""
	echo "Step 5: Select all records"
	local result=$(select_records "users" 2>/dev/null)
	assert_ok $? "Select all records"
	assert_contains "$result" "1:alice:alice@example.com:100" "Contains alice record"
	assert_contains "$result" "2:bob:bob@example.com:85" "Contains bob record"
	assert_contains "$result" "3:charlie:charlie@example.com:92" "Contains charlie record"
	assert_contains "$result" "4:diana:diana@example.com:100" "Contains diana record"

	echo ""
	echo "Step 6: Select filtered records"
	result=$(select_records "users" "score" "100" 2>/dev/null)
	assert_ok $? "Select filtered records (score=100)"
	assert_contains "$result" "alice" "Filter includes alice"
	assert_contains "$result" "diana" "Filter includes diana"
	if [[ "$result" != *"bob"* ]]; then
		echo -e "${Green}✓ PASS: Filter excludes bob (score=85)${Reset}"
		((PASS++))
	else
		echo -e "${Red}✗ FAIL: Filter should exclude bob${Reset}"
		((FAIL++))
	fi

	echo ""
	echo "Step 7: Update a record"
	update_record "users" "2" "score" "90" >/dev/null 2>&1
	assert_ok $? "Update bob's score"

	result=$(select_records "users" "id" "2" 2>/dev/null)
	assert_contains "$result" "90" "Bob's score updated to 90"

	echo ""
	echo "Step 8: Update string field"
	update_record "users" "3" "email" "charlie.new@example.com" >/dev/null 2>&1
	assert_ok $? "Update charlie's email"

	result=$(select_records "users" "id" "3" 2>/dev/null)
	assert_contains "$result" "charlie.new@example.com" "Charlie's email updated"

	echo ""
	echo "Step 9: Delete a record"
	delete_record "users" "4" >/dev/null 2>&1
	assert_ok $? "Delete diana (id=4)"

	pk_exists "users" "4"
	assert_fail $? "Diana no longer exists"

	echo ""
	echo "Step 10: Verify remaining records integrity"
	pk_exists "users" "1"
	assert_ok $? "Alice (id=1) still exists"

	pk_exists "users" "2"
	assert_ok $? "Bob (id=2) still exists"

	pk_exists "users" "3"
	assert_ok $? "Charlie (id=3) still exists"

	echo ""
	echo "Step 11: Create second table"
	create_table "products" "sku" "sku:string" "name:string" "price:int" >/dev/null 2>&1
	assert_ok $? "Create products table"

	insert_record "products" "ABC123" "Widget" "1999" >/dev/null 2>&1
	assert_ok $? "Insert product ABC123"

	insert_record "products" "XYZ789" "Gadget" "2999" >/dev/null 2>&1
	assert_ok $? "Insert product XYZ789"

	echo ""
	echo "Step 12: List tables"
	result=$(list_tables 2>/dev/null)
	assert_contains "$result" "users" "List includes users table"
	assert_contains "$result" "products" "List includes products table"

	echo ""
	echo "Step 13: Drop products table"
	drop_table "products" >/dev/null 2>&1
	assert_ok $? "Drop products table"
	assert_file_not_exists "$CURRENT_DB_PATH/products${META_EXT}" "Products meta file removed"
	assert_file_not_exists "$CURRENT_DB_PATH/products${DATA_EXT}" "Products data file removed"

	table_exists "products"
	assert_fail $? "Products table no longer exists"

	echo ""
	echo "Step 14: Verify users table still intact"
	table_exists "users"
	assert_ok $? "Users table still exists"

	echo ""
	echo "Step 15: Drop users table"
	drop_table "users" >/dev/null 2>&1
	assert_ok $? "Drop users table"

	echo ""
	echo "Step 16: Disconnect (reset connection variables)"
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""

	is_connected
	assert_fail $? "Not connected after disconnect"

	echo ""
	echo "Step 17: Drop database"
	drop_db "$TEST_DB" >/dev/null 2>&1
	assert_ok $? "Drop database"
	assert_dir_not_exists "$DATA_DIR/$TEST_DB" "Database directory removed"

	cleanup
}

# ============================================================================
# Error Recovery Test
# ============================================================================
test_error_recovery() {
	start_test_section "Error Recovery Test"
	cleanup

	# Create and connect to test database
	create_db "$TEST_DB" >/dev/null 2>&1
	connect_db "$TEST_DB" >/dev/null 2>&1
	create_table "test" "id" "id:int" "val:string" >/dev/null 2>&1

	# Insert valid record
	insert_record "test" "1" "first" >/dev/null 2>&1
	assert_ok $? "Insert first record"

	# Try invalid insert (duplicate PK)
	insert_record "test" "1" "duplicate" >/dev/null 2>&1
	assert_fail $? "Reject duplicate PK"

	# Verify original record unchanged
	local result=$(select_records "test" "id" "1" 2>/dev/null)
	assert_contains "$result" "first" "Original record unchanged after failed insert"

	# Try invalid update
	update_record "test" "1" "val" "has:colon" >/dev/null 2>&1
	assert_fail $? "Reject invalid update"

	# Verify record unchanged
	result=$(select_records "test" "id" "1" 2>/dev/null)
	assert_contains "$result" "first" "Record unchanged after failed update"

	# Insert more valid records
	insert_record "test" "2" "second" >/dev/null 2>&1
	insert_record "test" "3" "third" >/dev/null 2>&1

	# Try delete nonexistent
	delete_record "test" "999" >/dev/null 2>&1
	assert_fail $? "Reject delete nonexistent"

	# Verify records still exist
	pk_exists "test" "1"
	assert_ok $? "Record 1 still exists after failed delete"
	pk_exists "test" "2"
	assert_ok $? "Record 2 still exists after failed delete"
	pk_exists "test" "3"
	assert_ok $? "Record 3 still exists after failed delete"

	cleanup
}

# ============================================================================
# Concurrent Table Operations Test
# ============================================================================
test_multiple_tables() {
	start_test_section "Multiple Tables Test"
	cleanup

	# Create database and connect
	create_db "$TEST_DB" >/dev/null 2>&1
	connect_db "$TEST_DB" >/dev/null 2>&1

	# Create multiple tables
	create_table "table_a" "id" "id:int" "data:string" >/dev/null 2>&1
	create_table "table_b" "key" "key:string" "value:int" >/dev/null 2>&1
	create_table "table_c" "pk" "pk:int" "col1:string" "col2:int" >/dev/null 2>&1

	# Insert into each
	insert_record "table_a" "1" "A1" >/dev/null 2>&1
	insert_record "table_a" "2" "A2" >/dev/null 2>&1

	insert_record "table_b" "KEY1" "100" >/dev/null 2>&1
	insert_record "table_b" "KEY2" "200" >/dev/null 2>&1

	insert_record "table_c" "1" "C1" "10" >/dev/null 2>&1

	# Verify records exist in each table
	pk_exists "table_a" "1"
	assert_ok $? "table_a has record 1"
	pk_exists "table_a" "2"
	assert_ok $? "table_a has record 2"
	pk_exists "table_b" "KEY1"
	assert_ok $? "table_b has record KEY1"
	pk_exists "table_b" "KEY2"
	assert_ok $? "table_b has record KEY2"
	pk_exists "table_c" "1"
	assert_ok $? "table_c has record 1"

	# Operations on one table don't affect others
	delete_record "table_a" "1" >/dev/null 2>&1

	pk_exists "table_a" "1"
	assert_fail $? "table_a record 1 deleted"
	pk_exists "table_a" "2"
	assert_ok $? "table_a record 2 still exists"
	pk_exists "table_b" "KEY1"
	assert_ok $? "table_b unchanged"
	pk_exists "table_c" "1"
	assert_ok $? "table_c unchanged"

	# Drop one table, others remain
	drop_table "table_b" >/dev/null 2>&1

	table_exists "table_a"
	assert_ok $? "table_a still exists"

	table_exists "table_b"
	assert_fail $? "table_b no longer exists"

	table_exists "table_c"
	assert_ok $? "table_c still exists"

	cleanup
}

# ============================================================================
# Run All Tests
# ============================================================================
main() {
	echo ""
	echo "╔══════════════════════════════════════════════════════════╗"
	echo "║           BashDB Integration Tests                       ║"
	echo "╚══════════════════════════════════════════════════════════╝"

	test_full_workflow
	test_error_recovery
	test_multiple_tables

	cleanup
	print_test_summary "Integration Tests"
	exit $?
}

main "$@"
