#!/usr/bin/env bash

validate_meta_file() {
	local meta_file="$1"

	if [[ ! -f "$meta_file" ]]; then
		error "Meta file does not exist: $meta_file"
		return 1
	fi

	if [[ ! -s "$meta_file" ]]; then
		error "Meta file is empty: $meta_file"
		return 1
	fi

	local num_cols=$(grep "^COLUMNS=" "$meta_file" | cut -d'=' -f2)

	if [[ -z "$num_cols" ]]; then
		error "Meta file missing COLUMNS header: $meta_file"
		return 1
	fi

	if ! [[ "$num_cols" =~ ^[0-9]+$ ]] || [[ "$num_cols" -lt 1 ]]; then
		error "Invalid COLUMNS value in meta file: '$num_cols'"
		return 1
	fi

	local pk_line=$(grep "^# Primary Key:" "$meta_file")
	if [[ -z "$pk_line" ]]; then
		error "Meta file missing Primary Key header: $meta_file"
		return 1
	fi

	return 0
}

get_num_cols() {
	local meta_file="$1"
	local num_cols

	num_cols=$(grep "^COLUMNS=" "$meta_file" | cut -d'=' -f2)

	if [[ -z "$num_cols" ]] || ! [[ "$num_cols" =~ ^[0-9]+$ ]] || [[ "$num_cols" -lt 1 ]]; then
		return 1
	fi

	echo "$num_cols"
	return 0
}

get_pk() {
	local table_name="$1"
	local meta_file="${CURRENT_DB_PATH}/${table_name}${META_EXT}"

	local pk=$(grep "^# Primary Key:" "$meta_file" | cut -d':' -f2 | tr -d ' ')

	if [[ -z "$pk" ]]; then
		error "Primary key not found in meta file for table '$table_name'"
		return 1
	fi

	echo "$pk"
	return 0
}

get_column_index() {
	local table_name="$1"
	local col_name="$2"
	local meta_file="${CURRENT_DB_PATH}/${table_name}${META_EXT}"

	local idx=$(awk -F'=' -v col="$col_name" '
        /^COL_[0-9]+_NAME=/ {
            if ($2 == col) {
                gsub(/[^0-9]/, "", $1)
                print $1
                exit
            }
        }
    ' "$meta_file")

	echo "${idx:-0}"
}

get_column_type() {
	local table_name="$1"
	local col_name="$2"
	local meta_file="${CURRENT_DB_PATH}/${table_name}${META_EXT}"

	awk -F'=' -v col="$col_name" '
        /^COL_[0-9]+_NAME=/ { gsub(/[^0-9]/, "", $1); names[$1] = $2 }
        /^COL_[0-9]+_TYPE=/ { gsub(/[^0-9]/, "", $1); types[$1] = $2 }
        END {
            for (i in names) {
                if (names[i] == col) { print types[i]; exit }
            }
        }
    ' "$meta_file"
}
