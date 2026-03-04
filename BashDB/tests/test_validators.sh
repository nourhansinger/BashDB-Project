#!/usr/bin/env bash

# Test Validators
# Tests for validate_name, is_integer, validate_value functions

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"
source "$SCRIPT_DIR/test_framework.sh"

shopt -s extglob

# ============================================================================
# validate_name Tests
# ============================================================================
test_validate_name() {
	start_test_section "validate_name Tests"

	# Valid names
	validate_name "users" 2>/dev/null
	assert_ok $? "Valid name: 'users'"

	validate_name "my_table" 2>/dev/null
	assert_ok $? "Valid name with underscore: 'my_table'"

	validate_name "Table1" 2>/dev/null
	assert_ok $? "Valid name with number: 'Table1'"

	validate_name "a" 2>/dev/null
	assert_ok $? "Valid single character: 'a'"

	validate_name "_test" 2>/dev/null
	assert_ok $? "Valid name starting with underscore: '_test'"

	validate_name "A123" 2>/dev/null
	assert_ok $? "Valid name: 'A123'"

	validate_name "abc_123_XYZ" 2>/dev/null
	assert_ok $? "Valid mixed name: 'abc_123_XYZ'"

	# Invalid names - empty
	validate_name "" 2>/dev/null
	assert_fail $? "Reject empty name"

	# Invalid names - starts with number
	validate_name "123abc" 2>/dev/null
	assert_fail $? "Reject name starting with number: '123abc'"

	validate_name "1" 2>/dev/null
	assert_fail $? "Reject single digit: '1'"

	validate_name "0test" 2>/dev/null
	assert_fail $? "Reject name starting with zero: '0test'"

	# Invalid names - special characters
	validate_name "bad@name" 2>/dev/null
	assert_fail $? "Reject name with @: 'bad@name'"

	validate_name "my-table" 2>/dev/null
	assert_fail $? "Reject name with dash: 'my-table'"

	validate_name "my table" 2>/dev/null
	assert_fail $? "Reject name with space: 'my table'"

	validate_name "table!" 2>/dev/null
	assert_fail $? "Reject name with exclamation: 'table!'"

	validate_name "name.ext" 2>/dev/null
	assert_fail $? "Reject name with dot: 'name.ext'"

	validate_name "path/name" 2>/dev/null
	assert_fail $? "Reject name with slash: 'path/name'"

	# Invalid - just underscore
	validate_name "_" 2>/dev/null
	assert_fail $? "Reject just underscore: '_'"
}

# ============================================================================
# is_integer Tests
# ============================================================================
test_is_integer() {
	start_test_section "is_integer Tests"

	# Valid integers
	is_integer "0"
	assert_ok $? "Valid integer: '0'"

	is_integer "123"
	assert_ok $? "Valid positive integer: '123'"

	is_integer "-45"
	assert_ok $? "Valid negative integer: '-45'"

	is_integer "-0"
	assert_ok $? "Valid negative zero: '-0'"

	is_integer "999999999"
	assert_ok $? "Valid large integer: '999999999'"

	is_integer "-999999999"
	assert_ok $? "Valid large negative: '-999999999'"

	# Invalid - not integers
	is_integer "abc"
	assert_fail $? "Reject alphabetic: 'abc'"

	is_integer "12.5"
	assert_fail $? "Reject decimal: '12.5'"

	is_integer "1e5"
	assert_fail $? "Reject scientific notation: '1e5'"

	is_integer ""
	assert_fail $? "Reject empty string"

	is_integer "--5"
	assert_fail $? "Reject double dash: '--5'"

	is_integer "12a"
	assert_fail $? "Reject mixed: '12a'"

	is_integer "a12"
	assert_fail $? "Reject mixed: 'a12'"

	is_integer " 123"
	assert_fail $? "Reject leading space: ' 123'"

	is_integer "123 "
	assert_fail $? "Reject trailing space: '123 '"

	is_integer "1 2 3"
	assert_fail $? "Reject spaces in number: '1 2 3'"

	is_integer "+"
	assert_fail $? "Reject just plus sign: '+'"

	is_integer "-"
	assert_fail $? "Reject just minus sign: '-'"
}

# ============================================================================
# validate_value Tests
# ============================================================================
test_validate_value() {
	start_test_section "validate_value Tests"

	# Integer type - valid
	validate_value "123" "int" 2>/dev/null
	assert_ok $? "Valid int value: '123'"

	validate_value "-456" "int" 2>/dev/null
	assert_ok $? "Valid negative int: '-456'"

	validate_value "0" "int" 2>/dev/null
	assert_ok $? "Valid int zero: '0'"

	# Integer type - invalid
	validate_value "abc" "int" 2>/dev/null
	assert_fail $? "Reject string for int type: 'abc'"

	validate_value "12.5" "int" 2>/dev/null
	assert_fail $? "Reject decimal for int type: '12.5'"

	validate_value "12a" "int" 2>/dev/null
	assert_fail $? "Reject mixed for int type: '12a'"

	# String type - valid
	validate_value "hello" "string" 2>/dev/null
	assert_ok $? "Valid string: 'hello'"

	validate_value "Hello World" "string" 2>/dev/null
	assert_ok $? "Valid string with space: 'Hello World'"

	validate_value "test123" "string" 2>/dev/null
	assert_ok $? "Valid alphanumeric string: 'test123'"

	validate_value "special!@#\$%" "string" 2>/dev/null
	assert_ok $? "Valid string with special chars (except delimiter)"

	# String type - invalid (contains field delimiter)
	validate_value "hello:world" "string" 2>/dev/null
	assert_fail $? "Reject string containing delimiter ':'"

	validate_value "a:b:c" "string" 2>/dev/null
	assert_fail $? "Reject string with multiple delimiters"

	# Empty values - should pass for both types
	validate_value "" "int" 2>/dev/null
	assert_ok $? "Empty value allowed for int type"

	validate_value "" "string" 2>/dev/null
	assert_ok $? "Empty value allowed for string type"

	# Unknown type
	validate_value "test" "unknown" 2>/dev/null
	assert_fail $? "Reject unknown data type: 'unknown'"

	validate_value "123" "float" 2>/dev/null
	assert_fail $? "Reject unsupported type: 'float'"

	validate_value "test" "boolean" 2>/dev/null
	assert_fail $? "Reject unsupported type: 'boolean'"
}

# ============================================================================
# Run All Tests
# ============================================================================
main() {
	echo ""
	echo "╔══════════════════════════════════════════════════════════╗"
	echo "║           BashDB Validator Tests                         ║"
	echo "╚══════════════════════════════════════════════════════════╝"

	test_validate_name
	test_is_integer
	test_validate_value

	print_test_summary "Validator Tests"
	exit $?
}

main "$@"
