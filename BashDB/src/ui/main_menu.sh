#!/usr/bin/env bash

show_main_menu() {
	local menu=("CreateDB" "ListDB" "ConnectDB" "DropDB" "Exit")

	PS3="BashDB>> "
	select choice in "${menu[@]}"; do
		case $REPLY in
		1 | "CreateDB")
			handle_create_db
			;;
		2 | "ListDB")
			handle_list_db
			;;
		3 | "ConnectDB")
			handle_connect_db
			;;
		4 | "DropDB")
			handle_drop_db
			;;
		5 | "Exit")
			echo "Goodbye!"
			break
			;;
		*)
			error "Invalid choice"
			;;
		esac
	done
}

handle_create_db() {
	echo "Creating Database..."
	read -r -p "Enter database name: " db_name
	if [[ -z "$db_name" ]]; then
		error "Database name cannot be empty"
	elif create_db "$db_name"; then
		success "Database '$db_name' created."
	fi
}

handle_list_db() {
	echo "Databases:"
	list_dbs
}

handle_connect_db() {
	echo "Connect to Database..."
	list_dbs
	read -r -p "Enter database name: " db_name
	if [[ -z "$db_name" ]]; then
		error "Database name cannot be empty"
	elif connect_db "$db_name"; then
		success "Connected to '$db_name'."
		show_db_menu
		CURRENT_DB=""
		CURRENT_DB_PATH=""
		PS3="BashDB>> "
	fi
}

handle_drop_db() {
	echo "Drop Database..."
	list_dbs
	read -r -p "Enter database name to drop: " db_name
	if [[ -z "$db_name" ]]; then
		error "Database name cannot be empty"
	elif confirm "Are you sure you want to drop '$db_name'?"; then
		if drop_db "$db_name"; then
			success "Database '$db_name' dropped."
		fi
	else
		info "Operation cancelled."
	fi
}
