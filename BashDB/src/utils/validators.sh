#!/usr/bin/env bash

shopt -s extglob

validate_name() {
	local name="$1"

	if [[ -z "$name" ]]; then
		error "Name cannot be empty"
		return 1
	fi

	if [[ $name = [0-9]* ]]; then
		error "Name cannot start with a number"
		return 1
	fi

	case "$name" in
	_)
		error "Name cannot be just underscore"
		return 1
		;;
	+([a-zA-Z0-9_]))
		return 0
		;;
	*)
		error "Name contains special characters"
		return 1
		;;
	esac
}

is_integer() {
	if [[ "$1" =~ ^-?[0-9]+$ ]]; then
		return 0
	else
		return 1
	fi
}

validate_value() {
	local value="$1"
	local dtype="$2"

	if [[ -z "$value" ]]; then
		return 0
	fi

	case "$dtype" in
	int)
		if ! is_integer "$value"; then
			error "Value '$value' is not a valid integer"
			return 1
		fi
		;;
	string)
		if [[ "$value" == *"$FIELD_DELIMITER"* ]]; then
			error "String cannot contain the delimiter ':'"
			return 1
		fi
		;;
	*)
		error "Unknown data type '$dtype'"
		return 1
		;;
	esac

	return 0
}
