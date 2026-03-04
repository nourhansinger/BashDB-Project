#!/usr/bin/env bash

create_db() {
	local db_name="$1"

	if ! validate_name "$db_name"; then
		return 1
	fi

	local db_path="${DATA_DIR}/${db_name}"

	if [[ -d "$db_path" ]]; then
		error "Database '$db_name' already exists"
		return 1
	fi

	if mkdir -p "$db_path"; then
		return 0
	else
		error "Failed to create database '$db_name'"
		return 1
	fi
}

list_dbs() {
	if [[ ! -d "$DATA_DIR" ]]; then
		info "No databases found."
		return 0
	fi

	local data=$(ls -F "$DATA_DIR" 2>/dev/null | grep '/' | tr -d '/')

	if [[ -z "$data" ]]; then
		info "No databases found."
		return 0
	fi

	echo "$data"
}

drop_db() {
	local db_name="$1"

	if ! validate_name "$db_name"; then
		return 1
	fi

	local db_path="${DATA_DIR}/${db_name}"

	if [[ ! -d "$db_path" ]]; then
		error "Database '$db_name' does not exist"
		return 1
	fi

	if [[ "$CURRENT_DB" == "$db_name" ]]; then
		error "Cannot drop the currently connected database"
		return 1
	fi

	if rm -r "$db_path"; then
		return 0
	else
		error "Failed to drop database '$db_name'"
		return 1
	fi
}

connect_db() {
	local db_name="$1"

	if ! validate_name "$db_name"; then
		return 1
	fi

	local db_path="${DATA_DIR}/${db_name}"

	if [[ ! -d "$db_path" ]]; then
		error "Database '$db_name' does not exist"
		return 1
	fi

	export CURRENT_DB="$db_name"
	export CURRENT_DB_PATH="$db_path"

	return 0
}

is_connected() {
	if [[ -n "$CURRENT_DB" && -d "$CURRENT_DB_PATH" ]]; then
		return 0
	else
		return 1
	fi
}

require_connection() {
	if ! is_connected; then
		error "Not connected to any database"
		return 1
	fi
	return 0
}
