#!/usr/bin/env bash

pk_exists() {
	local table_name="$1"
	local pk_value="$2"

	local pk_col=$(get_pk "$table_name")

	if [[ $? -ne 0 ]] || [[ -z "$pk_col" ]]; then
		return 1
	fi

	local pk_col_index=$(get_column_index "$table_name" "$pk_col")

	if [[ "$pk_col_index" -eq 0 ]]; then
		return 1
	fi

	local data_file=$(get_data_path "$table_name")

	if [[ ! -f "$data_file" ]]; then
		return 1
	fi

	while IFS="$FIELD_DELIMITER" read -r -a fields; do
		local pk_in_file="${fields[$((pk_col_index - 1))]}"
		read -r pk_in_file <<<"$pk_in_file"

		if [[ "$pk_in_file" == "$pk_value" ]]; then
			return 0
		fi
	done <"$data_file"

	return 1
}


insert_record() {
	local table_name="$1"
	shift
	local values=("$@")

	if ! require_connection; then
		return 1
	fi

	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return 1
	fi

	local meta_file=$(get_meta_path "$table_name")
	local data_file=$(get_data_path "$table_name")

	if ! validate_meta_file "$meta_file"; then
		return 1
	fi

	local num_cols=$(get_num_cols "$meta_file")
	if [[ $? -ne 0 ]] || [[ -z "$num_cols" ]]; then
		error "Failed to get column count for table '$table_name'"
		return 1
	fi

	if [[ "${#values[@]}" -ne "$num_cols" ]]; then
		error "Expected $num_cols values, got ${#values[@]}"
		return 1
	fi

	local pk_col=$(get_pk "$table_name")
	if [[ $? -ne 0 ]] || [[ -z "$pk_col" ]]; then
		error "Failed to get primary key for table '$table_name'"
		return 1
	fi

	local pk_index=$(get_column_index "$table_name" "$pk_col")
	if [[ "$pk_index" -eq 0 ]]; then
		error "Primary key column '$pk_col' not found in table schema"
		return 1
	fi

	local pk_value="${values[$((pk_index - 1))]}"
	read -r pk_value <<<"$pk_value"

	if [[ -z "$pk_value" ]]; then
		error "Primary key cannot be empty"
		return 1
	fi

	if pk_exists "$table_name" "$pk_value"; then
		error "Primary key '$pk_value' already exists"
		return 1
	fi

	for ((i = 1; i <= "$num_cols"; i++)); do
		local col_name=$(grep "^COL_${i}_NAME=" "$meta_file" | cut -d'=' -f2)
		local col_type=$(grep "^COL_${i}_TYPE=" "$meta_file" | cut -d'=' -f2)

		if ! validate_value "${values[$((i - 1))]}" "$col_type"; then
			error "Invalid value '${values[$((i - 1))]}' for column '$col_name' of type '$col_type'"
			return 1
		fi
	done

	local record=$(
		IFS="$FIELD_DELIMITER"
		echo "${values[*]}"
	)
	echo "$record" >>"$data_file"

	return 0
}

select_records() {
	local table_name="$1"
	local filter_col="$2"
	local filter_val="$3"

	if ! require_connection; then
		return 1
	fi

	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return 1
	fi

	local meta_file=$(get_meta_path "$table_name")
	local data_file=$(get_data_path "$table_name")

	if ! validate_meta_file "$meta_file"; then
		return 1
	fi

	num_cols=$(get_num_cols "$meta_file")
	if [[ $? -ne 0 ]] || [[ -z "$num_cols" ]]; then
		error "Failed to get column count for table '$table_name'"
		return 1
	fi

	local headers=""
	for ((i = 1; i <= "$num_cols"; i++)); do
		local col_name=$(grep "^COL_${i}_NAME=" "$meta_file" | cut -d'=' -f2)
		if [[ -n "$headers" ]]; then
			headers="$headers$FIELD_DELIMITER$col_name"
		else
			headers="$col_name"
		fi
	done

	if [[ ! -f "$data_file" || ! -s "$data_file" ]]; then
		info "No records found"
		return 0
	fi

	local filter_index=0
	if [[ -n "$filter_col" ]]; then
		filter_index=$(get_column_index "$table_name" "$filter_col")
		if [[ "$filter_index" -eq 0 ]]; then
			error "Column '$filter_col' not found"
			return 1
		fi
	fi

	echo "$headers"
	echo "---"

	while IFS= read -r line; do
		IFS="$FIELD_DELIMITER" read -r -a fields <<<"$line"
		if [[ "$filter_index" -gt 0 && "${fields[$((filter_index - 1))]}" != "$filter_val" ]]; then
			continue
		fi
		echo "$line"
	done <"$data_file"

	return 0
}

delete_record() {
	local table_name="$1"
	local pk_value="$2"

	if ! require_connection; then
		return 1
	fi

	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return 1
	fi

	local data_file=$(get_data_path "$table_name")
	local pk_col=$(get_pk "$table_name")
	if [[ $? -ne 0 ]] || [[ -z "$pk_col" ]]; then
		error "Failed to get primary key for table '$table_name'"
		return 1
	fi

	local pk_index=$(get_column_index "$table_name" "$pk_col")
	if [[ "$pk_index" -eq 0 ]]; then
		error "Primary key column '$pk_col' not found in table schema"
		return 1
	fi

	if ! pk_exists "$table_name" "$pk_value"; then
		error "No record found with $pk_col = $pk_value"
		return 1
	fi

	local tmp_file="${data_file}.tmp"
	>"$tmp_file"

	while IFS="$FIELD_DELIMITER" read -r -a fields; do
		local pk_in_file="${fields[$((pk_index - 1))]}"
		read -r pk_in_file <<<"$pk_in_file"

		if [[ "$pk_in_file" != "$pk_value" ]]; then
			(
				IFS="$FIELD_DELIMITER"
				echo "${fields[*]}"
			) >>"$tmp_file"
		fi
	done <"$data_file"

	mv "$tmp_file" "$data_file"

	return 0
}

update_record() {
	local table_name="$1"
	local pk_value="$2"
	local update_col="$3"
	local new_val="$4"

	if ! require_connection; then
		return 1
	fi

	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return 1
	fi

	local col_index=$(get_column_index "$table_name" "$update_col")
	if [[ "$col_index" -eq 0 ]]; then
		error "Column '$update_col' not found"
		return 1
	fi

	local pk_col=$(get_pk "$table_name")
	if [[ $? -ne 0 ]] || [[ -z "$pk_col" ]]; then
		error "Failed to get primary key for table '$table_name'"
		return 1
	fi

	if [[ "$update_col" == "$pk_col" ]]; then
		error "Cannot update primary key column"
		return 1
	fi

	local col_type=$(get_column_type "$table_name" "$update_col")
	if ! validate_value "$new_val" "$col_type"; then
		error "Invalid value '$new_val' for type '$col_type'"
		return 1
	fi

	if ! pk_exists "$table_name" "$pk_value"; then
		error "No record found with $pk_col = $pk_value"
		return 1
	fi

	local pk_index=$(get_column_index "$table_name" "$pk_col")
	if [[ "$pk_index" -eq 0 ]]; then
		error "Primary key column '$pk_col' not found in table schema"
		return 1
	fi
	pk_index=$((pk_index - 1))
	local data_file=$(get_data_path "$table_name")
	local tmp_file="${data_file}.tmp"

	>"$tmp_file"
	while IFS="$FIELD_DELIMITER" read -r -a fields; do
		local pk_in_file="${fields[$pk_index]}"
		read -r pk_in_file <<<"$pk_in_file"

		if [[ "$pk_in_file" == "$pk_value" ]]; then
			fields[$((col_index - 1))]="$new_val"
		fi

		(
			IFS="$FIELD_DELIMITER"
			echo "${fields[*]}"
		) >>"$tmp_file"
	done <"$data_file"

	mv "$tmp_file" "$data_file"
	return 0
}
