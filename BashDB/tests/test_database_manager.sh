#!/usr/bin/env bash

# Test Database Manager
# Tests for create_db, list_dbs, drop_db, connect_db, is_connected, require_connection

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
source "$SCRIPT_DIR/test_framework.sh"

shopt -s extglob

TEST_DB_PREFIX="test_dbmgr_$$"

# Cleanup before and after tests
cleanup() {
	rm -rf "$DATA_DIR"/${TEST_DB_PREFIX}* 2>/dev/null
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""
}

# ============================================================================
# create_db Tests
# ============================================================================
test_create_db() {
	start_test_section "create_db Tests"
	cleanup

	# Valid database creation
	create_db "${TEST_DB_PREFIX}_valid" >/dev/null 2>&1
	assert_ok $? "Create valid database"
	assert_dir_exists "$DATA_DIR/${TEST_DB_PREFIX}_valid" "Database directory created"

	# Duplicate database
	create_db "${TEST_DB_PREFIX}_valid" >/dev/null 2>&1
	assert_fail $? "Reject duplicate database creation"

	# Invalid names
	create_db "" >/dev/null 2>&1
	assert_fail $? "Reject empty database name"

	create_db "123invalid" >/dev/null 2>&1
	assert_fail $? "Reject name starting with number"

	create_db "bad@name" >/dev/null 2>&1
	assert_fail $? "Reject name with special characters"

	create_db "space name" >/dev/null 2>&1
	assert_fail $? "Reject name with spaces"

	# Valid with underscores
	create_db "${TEST_DB_PREFIX}_under_score" >/dev/null 2>&1
	assert_ok $? "Create database with underscores"

	cleanup
}

# ============================================================================
# list_dbs Tests
# ============================================================================
test_list_dbs() {
	start_test_section "list_dbs Tests"
	cleanup

	# Count existing databases before our tests
	local existing_count=$(ls -1d "$DATA_DIR"/*/ 2>/dev/null | wc -l | tr -d ' ')

	# Note: We can't test "no databases" if there are pre-existing ones
	# Instead, test that our new databases are listed

	# Create some test databases
	mkdir -p "$DATA_DIR/${TEST_DB_PREFIX}_db1"
	mkdir -p "$DATA_DIR/${TEST_DB_PREFIX}_db2"
	mkdir -p "$DATA_DIR/${TEST_DB_PREFIX}_db3"

	local result=$(list_dbs 2>/dev/null)
	assert_contains "$result" "${TEST_DB_PREFIX}_db1" "List contains first database"
	assert_contains "$result" "${TEST_DB_PREFIX}_db2" "List contains second database"
	assert_contains "$result" "${TEST_DB_PREFIX}_db3" "List contains third database"

	# Verify correct count (existing + 3 new)
	local new_count=$(echo "$result" | grep -c "${TEST_DB_PREFIX}")
	assert_eq "3" "$new_count" "Created exactly 3 test databases"

	# Create a file (not directory) - should not be listed
	touch "$DATA_DIR/${TEST_DB_PREFIX}_file.txt"
	result=$(list_dbs 2>/dev/null)
	if [[ "$result" != *"${TEST_DB_PREFIX}_file.txt"* ]]; then
		echo -e "${Green}✓ PASS: Files are not listed as databases${Reset}"
		((PASS++))
	else
		echo -e "${Red}✗ FAIL: File incorrectly listed as database${Reset}"
		((FAIL++))
	fi
	rm -f "$DATA_DIR/${TEST_DB_PREFIX}_file.txt"

	cleanup
}

# ============================================================================
# drop_db Tests
# ============================================================================
test_drop_db() {
	start_test_section "drop_db Tests"
	cleanup

	# Create a database to drop
	mkdir -p "$DATA_DIR/${TEST_DB_PREFIX}_todrop"
	touch "$DATA_DIR/${TEST_DB_PREFIX}_todrop/somefile.txt"

	# Drop existing database
	drop_db "${TEST_DB_PREFIX}_todrop" >/dev/null 2>&1
	assert_ok $? "Drop existing database"
	assert_dir_not_exists "$DATA_DIR/${TEST_DB_PREFIX}_todrop" "Directory removed after drop"

	# Drop nonexistent database
	drop_db "${TEST_DB_PREFIX}_nonexistent" >/dev/null 2>&1
	assert_fail $? "Reject dropping nonexistent database"

	# Drop with invalid name
	drop_db "" >/dev/null 2>&1
	assert_fail $? "Reject dropping with empty name"

	drop_db "123invalid" >/dev/null 2>&1
	assert_fail $? "Reject dropping with invalid name"

	# Cannot drop currently connected database
	mkdir -p "$DATA_DIR/${TEST_DB_PREFIX}_connected"
	export CURRENT_DB="${TEST_DB_PREFIX}_connected"
	export CURRENT_DB_PATH="$DATA_DIR/${TEST_DB_PREFIX}_connected"

	drop_db "${TEST_DB_PREFIX}_connected" >/dev/null 2>&1
	assert_fail $? "Reject dropping currently connected database"
	assert_dir_exists "$DATA_DIR/${TEST_DB_PREFIX}_connected" "Connected database not removed"

	cleanup
}

# ============================================================================
# connect_db Tests
# ============================================================================
test_connect_db() {
	start_test_section "connect_db Tests"
	cleanup

	# Create a database to connect to
	mkdir -p "$DATA_DIR/${TEST_DB_PREFIX}_toconnect"

	# Connect to existing database
	connect_db "${TEST_DB_PREFIX}_toconnect" >/dev/null 2>&1
	assert_ok $? "Connect to existing database"
	assert_eq "${TEST_DB_PREFIX}_toconnect" "$CURRENT_DB" "CURRENT_DB is set correctly"
	assert_eq "$DATA_DIR/${TEST_DB_PREFIX}_toconnect" "$CURRENT_DB_PATH" "CURRENT_DB_PATH is set correctly"

	# Reset connection
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""

	# Connect to nonexistent database
	connect_db "${TEST_DB_PREFIX}_nonexistent" >/dev/null 2>&1
	assert_fail $? "Reject connecting to nonexistent database"
	assert_eq "" "$CURRENT_DB" "CURRENT_DB unchanged on failed connect"

	# Connect with invalid name
	connect_db "" >/dev/null 2>&1
	assert_fail $? "Reject connecting with empty name"

	connect_db "123invalid" >/dev/null 2>&1
	assert_fail $? "Reject connecting with invalid name"

	cleanup
}

# ============================================================================
# is_connected Tests
# ============================================================================
test_is_connected() {
	start_test_section "is_connected Tests"
	cleanup

	# Not connected
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""

	is_connected
	assert_fail $? "is_connected returns false when not connected"

	# Set CURRENT_DB but path doesn't exist
	export CURRENT_DB="fake_db"
	export CURRENT_DB_PATH="$DATA_DIR/fake_db"

	is_connected
	assert_fail $? "is_connected returns false when path doesn't exist"

	# Properly connected
	mkdir -p "$DATA_DIR/${TEST_DB_PREFIX}_connected"
	export CURRENT_DB="${TEST_DB_PREFIX}_connected"
	export CURRENT_DB_PATH="$DATA_DIR/${TEST_DB_PREFIX}_connected"

	is_connected
	assert_ok $? "is_connected returns true when properly connected"

	cleanup
}

# ============================================================================
# require_connection Tests
# ============================================================================
test_require_connection() {
	start_test_section "require_connection Tests"
	cleanup

	# Not connected
	export CURRENT_DB=""
	export CURRENT_DB_PATH=""

	require_connection >/dev/null 2>&1
	assert_fail $? "require_connection fails when not connected"

	# Properly connected
	mkdir -p "$DATA_DIR/${TEST_DB_PREFIX}_conn"
	export CURRENT_DB="${TEST_DB_PREFIX}_conn"
	export CURRENT_DB_PATH="$DATA_DIR/${TEST_DB_PREFIX}_conn"

	require_connection >/dev/null 2>&1
	assert_ok $? "require_connection succeeds when connected"

	cleanup
}

# ============================================================================
# Run All Tests
# ============================================================================
main() {
	echo ""
	echo "╔══════════════════════════════════════════════════════════╗"
	echo "║         BashDB Database Manager Tests                    ║"
	echo "╚══════════════════════════════════════════════════════════╝"

	test_create_db
	test_list_dbs
	test_drop_db
	test_connect_db
	test_is_connected
	test_require_connection

	cleanup
	print_test_summary "Database Manager Tests"
	exit $?
}

main "$@"
