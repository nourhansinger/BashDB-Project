#!/usr/bin/env bash

show_db_menu() {
	local menu=("CreateTable" "ListTables" "DropTable" "Insert" "Select" "Delete" "Update" "Back")

	PS3="$CURRENT_DB>> "
	select choice in "${menu[@]}"; do
		case $REPLY in
		1 | "CreateTable")
			handle_create_table
			;;
		2 | "ListTables")
			handle_list_tables
			;;
		3 | "DropTable")
			handle_drop_table
			;;
		4 | "Insert")
			handle_insert
			;;
		5 | "Select")
			handle_select
			;;
		6 | "Delete")
			handle_delete
			;;
		7 | "Update")
			handle_update
			;;
		8 | "Back")
			echo "Returning to main menu..."
			break
			;;
		*)
			error "Invalid choice"
			;;
		esac
	done
}

handle_create_table() {
	echo "Create Table..."
	read -r -p "Enter table name: " table_name
	if [[ -z "$table_name" ]]; then
		error "Table name cannot be empty"
		return
	fi
	if ! validate_name "$table_name"; then
		return
	fi
	if table_exists "$table_name"; then
		error "Table '$table_name' already exists"
		return
	fi

	echo "Define columns (empty name to finish):"
	local col_defs=()
	local col_num=1
	local first_col=""

	while true; do
		read -r -p "Column $col_num name: " col_name
		if [[ -z "$col_name" ]]; then
			if [[ ${#col_defs[@]} -eq 0 ]]; then
				error "At least one column is required"
				continue
			fi
			break
		fi
		if ! validate_name "$col_name"; then
			continue
		fi
		if [[ $col_num -eq 1 ]]; then
			first_col="$col_name"
		fi

		while true; do
			read -r -p "Column '$col_name' type (int/string): " col_type
			if [[ "$col_type" == "int" ]] || [[ "$col_type" == "string" ]]; then
				break
			fi
			error "Invalid type. Use 'int' or 'string'"
		done

		col_defs+=("${col_name}:${col_type}")
		((col_num++))
	done

	echo "Primary key: $first_col"
	if create_table "$table_name" "$first_col" "${col_defs[@]}"; then
		success "Table '$table_name' created."
	fi
}

handle_list_tables() {
	echo "Tables:"
	list_tables
}

handle_drop_table() {
	echo "Drop Table..."
	list_tables
	read -r -p "Enter table name to drop: " table_name
	if [[ -z "$table_name" ]]; then
		error "Table name cannot be empty"
	elif confirm "Are you sure you want to drop '$table_name'?"; then
		if drop_table "$table_name"; then
			success "Table '$table_name' dropped."
		fi
	else
		info "Operation cancelled."
	fi
}

handle_insert() {
	echo "Insert Record..."
	list_tables
	read -r -p "Enter table name: " table_name
	if [[ -z "$table_name" ]]; then
		error "Table name cannot be empty"
		return
	fi
	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return
	fi

	local meta_file="${CURRENT_DB_PATH}/${table_name}${META_EXT}"

	if ! validate_meta_file "$meta_file"; then
		return
	fi

	print_schema "$table_name"

	local num_cols=$(get_num_cols "$meta_file")
	if [[ $? -ne 0 ]] || [[ -z "$num_cols" ]]; then
		error "Failed to get column count for table '$table_name'"
		return
	fi

	local pk_col=$(get_pk "$table_name")

	local values=()
	for ((i = 1; i <= "$num_cols"; i++)); do
		local col_name=$(grep "^COL_${i}_NAME=" "$meta_file" | cut -d'=' -f2)
		local col_type=$(grep "^COL_${i}_TYPE=" "$meta_file" | cut -d'=' -f2)
		local pk_marker=""
		if [[ "$col_name" == "$pk_col" ]]; then
			pk_marker=" [PK]"
		fi

		local value=""
		while true; do
			read -r -p "Enter $col_name ($col_type)$pk_marker: " value
			if validate_value "$value" "$col_type"; then
				break
			fi
		done
		values+=("$value")
	done

	if insert_record "$table_name" "${values[@]}"; then
		success "Record inserted."
	fi
}

handle_select() {
	echo "Select Records..."
	list_tables
	read -r -p "Enter table name: " table_name
	if [[ -z "$table_name" ]]; then
		error "Table name cannot be empty"
		return
	fi
	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return
	fi

	read -r -p "Filter column (empty for all): " filter_col
	if [[ -n "$filter_col" ]]; then
		read -r -p "Filter value: " filter_val
		select_records "$table_name" "$filter_col" "$filter_val"
	else
		select_records "$table_name"
	fi
}

handle_delete() {
	echo "Delete Record..."
	list_tables
	read -r -p "Enter table name: " table_name
	if [[ -z "$table_name" ]]; then
		error "Table name cannot be empty"
		return
	fi
	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return
	fi

	select_records "$table_name"
	local pk_col=$(get_pk "$table_name")
	read -r -p "Enter $pk_col to delete: " pk_val
	if [[ -z "$pk_val" ]]; then
		error "Value cannot be empty"
	elif confirm "Delete record with $pk_col=$pk_val?"; then
		if delete_record "$table_name" "$pk_val"; then
			success "Record deleted."
		fi
	else
		info "Operation cancelled."
	fi
}

handle_update() {
	echo "Update Record..."
	list_tables
	read -r -p "Enter table name: " table_name
	if [[ -z "$table_name" ]]; then
		error "Table name cannot be empty"
		return
	fi
	if ! table_exists "$table_name"; then
		error "Table '$table_name' does not exist"
		return
	fi

	print_schema "$table_name"
	select_records "$table_name"

	local pk_col=$(get_pk "$table_name")
	read -r -p "Enter $pk_col of record to update: " pk_val
	if [[ -z "$pk_val" ]]; then
		error "Value cannot be empty"
		return
	fi
	if ! pk_exists "$table_name" "$pk_val"; then
		error "No record found with $pk_col=$pk_val"
		return
	fi

	read -r -p "Enter column to update: " update_col
	if [[ -z "$update_col" ]]; then
		error "Column name cannot be empty"
		return
	fi
	if [[ "$update_col" == "$pk_col" ]]; then
		error "Cannot update primary key column"
		return
	fi

	local col_type=$(get_column_type "$table_name" "$update_col")
	if [[ -z "$col_type" ]]; then
		error "Column '$update_col' not found"
		return
	fi

	read -r -p "Enter new value for $update_col ($col_type): " new_val
	if ! validate_value "$new_val" "$col_type"; then
		return
	fi

	if update_record "$table_name" "$pk_val" "$update_col" "$new_val"; then
		success "Record updated."
	fi
}
