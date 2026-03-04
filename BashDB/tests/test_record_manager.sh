#!/usr/bin/env bash

# Test Record Manager
# Tests for insert_record, select_records, delete_record, update_record, pk_exists

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
source "$SCRIPT_DIR/test_framework.sh"

shopt -s extglob

# Setup test database with a sample table
setup() {
	setup_test_env "test_rec_$$"
	create_table "employees" "id" "id:int" "name:string" "age:int" >/dev/null 2>&1
}

# Cleanup
cleanup() {
	cleanup_test_env
}

# ============================================================================
# insert_record Tests
# ============================================================================
test_insert_record() {
	start_test_section "insert_record Tests"
	setup

	# Valid insert
	insert_record "employees" "1" "Alice" "30" >/dev/null 2>&1
	assert_ok $? "Insert valid record"

	# Verify record exists in file
	local content=$(cat "$CURRENT_DB_PATH/employees${DATA_EXT}")
	assert_contains "$content" "1:Alice:30" "Record written to data file"

	# Insert more records
	insert_record "employees" "2" "Bob" "25" >/dev/null 2>&1
	assert_ok $? "Insert second record"

	insert_record "employees" "3" "Charlie" "35" >/dev/null 2>&1
	assert_ok $? "Insert third record"

	# Verify count
	local count=$(wc -l <"$CURRENT_DB_PATH/employees${DATA_EXT}" | tr -d ' ')
	assert_eq "3" "$count" "Table has 3 records"

	# Duplicate primary key
	insert_record "employees" "1" "Duplicate" "40" >/dev/null 2>&1
	assert_fail $? "Reject duplicate primary key"

	# Wrong number of values
	insert_record "employees" "4" "OnlyTwo" >/dev/null 2>&1
	assert_fail $? "Reject wrong number of values (too few)"

	insert_record "employees" "5" "TooMany" "30" "Extra" >/dev/null 2>&1
	assert_fail $? "Reject wrong number of values (too many)"

	# Empty primary key
	insert_record "employees" "" "NoPK" "25" >/dev/null 2>&1
	assert_fail $? "Reject empty primary key"

	# Type mismatch - string in int column
	insert_record "employees" "abc" "InvalidPK" "30" >/dev/null 2>&1
	assert_fail $? "Reject non-integer primary key"

	insert_record "employees" "6" "ValidName" "notanumber" >/dev/null 2>&1
	assert_fail $? "Reject non-integer in int column (age)"

	# String with delimiter
	insert_record "employees" "7" "Name:With:Colons" "30" >/dev/null 2>&1
	assert_fail $? "Reject string containing delimiter"

	cleanup

	# Without connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	insert_record "employees" "10" "Test" "30" >/dev/null 2>&1
	assert_fail $? "Reject insert without connection"

	# Into nonexistent table
	setup
	insert_record "nonexistent" "1" "Test" "30" >/dev/null 2>&1
	assert_fail $? "Reject insert into nonexistent table"

	cleanup
}

# ============================================================================
# pk_exists Tests
# ============================================================================
test_pk_exists() {
	start_test_section "pk_exists Tests"
	setup

	# Insert some records
	insert_record "employees" "1" "Alice" "30" >/dev/null 2>&1
	insert_record "employees" "2" "Bob" "25" >/dev/null 2>&1

	# Existing PK
	pk_exists "employees" "1"
	assert_ok $? "pk_exists returns true for existing PK=1"

	pk_exists "employees" "2"
	assert_ok $? "pk_exists returns true for existing PK=2"

	# Nonexistent PK
	pk_exists "employees" "999"
	assert_fail $? "pk_exists returns false for nonexistent PK=999"

	pk_exists "employees" "0"
	assert_fail $? "pk_exists returns false for nonexistent PK=0"

	# Empty table
	create_table "empty_table" "id" "id:int" >/dev/null 2>&1
	pk_exists "empty_table" "1"
	assert_fail $? "pk_exists returns false for empty table"

	cleanup
}

# ============================================================================
# select_records Tests
# ============================================================================
test_select_records() {
	start_test_section "select_records Tests"
	setup

	# Select from empty table
	local result=$(select_records "employees" 2>/dev/null)
	assert_contains "$result" "No records" "Empty table shows no records message"

	# Insert test data
	insert_record "employees" "1" "Alice" "30" >/dev/null 2>&1
	insert_record "employees" "2" "Bob" "25" >/dev/null 2>&1
	insert_record "employees" "3" "Charlie" "30" >/dev/null 2>&1

	# Select all
	result=$(select_records "employees" 2>/dev/null)
	assert_ok $? "Select all records succeeds"
	assert_contains "$result" "id:name:age" "Output includes header"
	assert_contains "$result" "1:Alice:30" "Output includes first record"
	assert_contains "$result" "2:Bob:25" "Output includes second record"
	assert_contains "$result" "3:Charlie:30" "Output includes third record"

	# Select with filter
	result=$(select_records "employees" "age" "30" 2>/dev/null)
	assert_ok $? "Filtered select succeeds"
	assert_contains "$result" "1:Alice:30" "Filter returns first matching record"
	assert_contains "$result" "3:Charlie:30" "Filter returns second matching record"
	if [[ "$result" != *"2:Bob:25"* ]]; then
		echo -e "${Green}✓ PASS: Filter excludes non-matching record${Reset}"
		((PASS++))
	else
		echo -e "${Red}✗ FAIL: Filter should exclude non-matching record${Reset}"
		((FAIL++))
	fi

	# Filter on nonexistent column
	select_records "employees" "nonexistent" "value" >/dev/null 2>&1
	assert_fail $? "Reject filter on nonexistent column"

	# Filter with no matches
	result=$(select_records "employees" "age" "100" 2>/dev/null)
	# Should still succeed but show only headers
	assert_ok $? "Select with no matches still succeeds"

	cleanup

	# Without connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	select_records "employees" >/dev/null 2>&1
	assert_fail $? "Reject select without connection"

	# From nonexistent table
	setup
	select_records "nonexistent" >/dev/null 2>&1
	assert_fail $? "Reject select from nonexistent table"

	cleanup
}

# ============================================================================
# delete_record Tests
# ============================================================================
test_delete_record() {
	start_test_section "delete_record Tests"
	setup

	# Insert test data
	insert_record "employees" "1" "Alice" "30" >/dev/null 2>&1
	insert_record "employees" "2" "Bob" "25" >/dev/null 2>&1
	insert_record "employees" "3" "Charlie" "35" >/dev/null 2>&1

	# Delete existing record
	delete_record "employees" "2" >/dev/null 2>&1
	assert_ok $? "Delete existing record"

	# Verify deletion
	pk_exists "employees" "2"
	assert_fail $? "Deleted record no longer exists"

	local count=$(wc -l <"$CURRENT_DB_PATH/employees${DATA_EXT}" | tr -d ' ')
	assert_eq "2" "$count" "Table has 2 records after delete"

	# Verify other records still exist
	pk_exists "employees" "1"
	assert_ok $? "Other records still exist (record 1)"

	pk_exists "employees" "3"
	assert_ok $? "Other records still exist (record 3)"

	# Delete nonexistent record
	delete_record "employees" "999" >/dev/null 2>&1
	assert_fail $? "Reject deleting nonexistent record"

	# Delete from nonexistent table
	delete_record "nonexistent" "1" >/dev/null 2>&1
	assert_fail $? "Reject delete from nonexistent table"

	cleanup

	# Without connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	delete_record "employees" "1" >/dev/null 2>&1
	assert_fail $? "Reject delete without connection"
}

# ============================================================================
# update_record Tests
# ============================================================================
test_update_record() {
	start_test_section "update_record Tests"
	setup

	# Insert test data
	insert_record "employees" "1" "Alice" "30" >/dev/null 2>&1
	insert_record "employees" "2" "Bob" "25" >/dev/null 2>&1

	# Valid update
	update_record "employees" "1" "name" "Alicia" >/dev/null 2>&1
	assert_ok $? "Update existing record"

	# Verify update
	local content=$(grep "^1:" "$CURRENT_DB_PATH/employees${DATA_EXT}")
	assert_contains "$content" "Alicia" "Record updated correctly"

	# Update integer column
	update_record "employees" "2" "age" "26" >/dev/null 2>&1
	assert_ok $? "Update integer column"

	content=$(grep "^2:" "$CURRENT_DB_PATH/employees${DATA_EXT}")
	assert_contains "$content" "26" "Integer column updated correctly"

	# Attempt to update primary key
	update_record "employees" "1" "id" "100" >/dev/null 2>&1
	assert_fail $? "Reject updating primary key column"

	# Update nonexistent column
	update_record "employees" "1" "nonexistent" "value" >/dev/null 2>&1
	assert_fail $? "Reject updating nonexistent column"

	# Update with type mismatch
	update_record "employees" "1" "age" "notanumber" >/dev/null 2>&1
	assert_fail $? "Reject type mismatch in update"

	# Update nonexistent record
	update_record "employees" "999" "name" "Nobody" >/dev/null 2>&1
	assert_fail $? "Reject updating nonexistent record"

	# Update in nonexistent table
	update_record "nonexistent" "1" "col" "val" >/dev/null 2>&1
	assert_fail $? "Reject update in nonexistent table"

	# Update with string containing delimiter
	update_record "employees" "1" "name" "Name:With:Colon" >/dev/null 2>&1
	assert_fail $? "Reject string value containing delimiter"

	cleanup

	# Without connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
	update_record "employees" "1" "name" "Test" >/dev/null 2>&1
	assert_fail $? "Reject update without connection"
}

# ============================================================================
# Edge Cases
# ============================================================================
test_edge_cases() {
	start_test_section "Edge Case Tests"
	setup

	# Create table with single column (just PK)
	create_table "single_col" "id" "id:int" >/dev/null 2>&1

	insert_record "single_col" "1" >/dev/null 2>&1
	assert_ok $? "Insert into single-column table"

	insert_record "single_col" "2" >/dev/null 2>&1
	assert_ok $? "Insert second record into single-column table"

	# String PK table
	create_table "string_pk" "code" "code:string" "value:int" >/dev/null 2>&1

	insert_record "string_pk" "ABC" "100" >/dev/null 2>&1
	assert_ok $? "Insert with string primary key"

	insert_record "string_pk" "ABC" "200" >/dev/null 2>&1
	assert_fail $? "Reject duplicate string primary key"

	pk_exists "string_pk" "ABC"
	assert_ok $? "String PK exists check works"

	delete_record "string_pk" "ABC" >/dev/null 2>&1
	assert_ok $? "Delete with string PK works"

	# Empty string values (allowed)
	create_table "nullable" "id" "id:int" "optional:string" >/dev/null 2>&1

	insert_record "nullable" "1" "" >/dev/null 2>&1
	assert_ok $? "Insert with empty string value allowed"

	# Negative integer PK
	create_table "neg_pk" "id" "id:int" "data:string" >/dev/null 2>&1

	insert_record "neg_pk" "-1" "negative" >/dev/null 2>&1
	assert_ok $? "Insert with negative integer PK"

	pk_exists "neg_pk" "-1"
	assert_ok $? "Negative PK exists check works"

	insert_record "neg_pk" "-1" "duplicate" >/dev/null 2>&1
	assert_fail $? "Reject duplicate negative PK"

	cleanup
}

# ============================================================================
# Run All Tests
# ============================================================================
main() {
	echo ""
	echo "╔══════════════════════════════════════════════════════════╗"
	echo "║           BashDB Record Manager Tests                    ║"
	echo "╚══════════════════════════════════════════════════════════╝"

	test_insert_record
	test_pk_exists
	test_select_records
	test_delete_record
	test_update_record
	test_edge_cases

	cleanup
	print_test_summary "Record Manager Tests"
	exit $?
}

main "$@"
