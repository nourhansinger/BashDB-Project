#!/usr/bin/env bash

success() {
	echo -e "${Green}$1${Reset}"
}

error() {
	echo -e "${Red}Error: $1${Reset}"
}

info() {
	echo -e "${Cyan}$1${Reset}"
}

confirm() {
	local response
	echo -en "${Yellow}$1 [y/N]: ${Reset}"
	read -r response
	case "$response" in
	[yY] | [yY][eE][sS]) return 0 ;;
	*) return 1 ;;
	esac
}
