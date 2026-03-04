#!/usr/bin/env bash

print_schema() {
	local table_name="$1"

	if ! table_exists "$table_name"; then
		return 1
	fi

	echo "Table: $table_name"
	get_schema "$table_name"
}
