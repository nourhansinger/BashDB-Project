#!/usr/bin/env bash

shopt -s extglob

SCRIPT_DIR="$(
	cd "$(dirname "${BASH_SOURCE[0]}")"
	pwd
)"

source "$SCRIPT_DIR/src/utils/config.sh"
source "$SCRIPT_DIR/src/utils/colors.sh"
source "$SCRIPT_DIR/src/utils/utils.sh"
source "$SCRIPT_DIR/src/utils/validators.sh"
source "$SCRIPT_DIR/src/utils/formatters.sh"

source "$SCRIPT_DIR/src/core/schema_manager.sh"
source "$SCRIPT_DIR/src/core/database_manager.sh"
source "$SCRIPT_DIR/src/core/table_manager.sh"
source "$SCRIPT_DIR/src/core/record_manager.sh"

source "$SCRIPT_DIR/src/ui/db_menu.sh"
source "$SCRIPT_DIR/src/ui/main_menu.sh"

init_system() {
	if [[ ! -d "$DATA_DIR" ]]; then
		mkdir -p "$DATA_DIR"
	fi
}

main() {
	init_system
	echo "Welcome to BashDB"
	show_main_menu
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
	main "$@"
fi
