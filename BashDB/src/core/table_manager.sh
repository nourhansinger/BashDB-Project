#!/usr/bin/env bash

create_table() {
	local table_name="$1"
	local pk_column="$2"
	shift 2
	local col_defs=("$@")

	if ! require_connection; then
		return 1
	fi

	if ! validate_name "$table_name"; then
		return 1
	fi

	local meta_file="${CURRENT_DB_PATH}/${table_name}${META_EXT}"
	local data_file="${CURRENT_DB_PATH}/${table_name}${DATA_EXT}"

	if [[ -f "$meta_file" ]]; then
		error "Table '$table_name' already exists"
		return 1
	fi

	{
		echo "# Primary Key: $pk_column"
		echo "COLUMNS=${#col_defs[@]}"
		local idx=1
		for def in "${col_defs[@]}"; do
			local col_name=$(echo "$def" | cut -d':' -f1)
			local col_type=$(echo "$def" | cut -d':' -f2)
			local is_pk="false"
			if [[ "$col_name" == "$pk_column" ]]; then
				is_pk="true"
			fi
			echo "COL_${idx}_NAME=${col_name}"
			echo "COL_${idx}_TYPE=${col_type}"
			echo "COL_${idx}_PK=${is_pk}"
			((idx++))
		done
	} >"$meta_file"

	touch "$data_file"

	return 0
}

list_tables() {
	if ! require_connection; then
		return 1
	fi

	local tables=$(ls "$CURRENT_DB_PATH" 2>/dev/null | grep "${META_EXT}$" | sed "s/${META_EXT}$//")

	if [[ -z "$tables" ]]; then
		info "No tables in database '$CURRENT_DB'."
		return 0
	fi

	echo "$tables"
}

drop_table() {
	local table_name="$1"

	if ! require_connection; then
		return 1
	fi

	if ! validate_name "$table_name"; then
		return 1
	fi

	local meta_file="${CURRENT_DB_PATH}/${table_name}${META_EXT}"
	local data_file="${CURRENT_DB_PATH}/${table_name}${DATA_EXT}"

	if [[ ! -f "$meta_file" ]]; then
		error "Table '$table_name' does not exist"
		return 1
	fi

	rm -f "$meta_file" "$data_file"

	return 0
}

table_exists() {
	local table_name="$1"

	if ! is_connected; then
		return 1
	fi

	if [[ -f "${CURRENT_DB_PATH}/${table_name}${META_EXT}" ]]; then
		return 0
	else
		return 1
	fi
}

get_schema() {
	local table_name="$1"

	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return 1
	fi

	local meta_file="${CURRENT_DB_PATH}/${table_name}${META_EXT}"

	if ! validate_meta_file "$meta_file"; then
		return 1
	fi

	local num_cols
	num_cols=$(get_num_cols "$meta_file")
	if [[ $? -ne 0 ]] || [[ -z "$num_cols" ]]; then
		error "Failed to get column count for table '$table_name'"
		return 1
	fi

	echo "Columns: $num_cols"

	for ((i = 1; i <= "$num_cols"; i++)); do
		local col_name=$(grep "^COL_${i}_NAME=" "$meta_file" | cut -d'=' -f2)
		local col_type=$(grep "^COL_${i}_TYPE=" "$meta_file" | cut -d'=' -f2)
		local col_pk=$(grep "^COL_${i}_PK=" "$meta_file" | cut -d'=' -f2)
		local pk_marker=""
		if [[ "$col_pk" == "true" ]]; then
			pk_marker=" [PK]"
		fi
		echo "  $i. $col_name ($col_type)$pk_marker"
	done
}

get_meta_path() {
	echo "${CURRENT_DB_PATH}/$1${META_EXT}"
}

get_data_path() {
	echo "${CURRENT_DB_PATH}/$1${DATA_EXT}"
}
