#!/usr/bin/env bash

export DBMS_ROOT="$(
	cd "$(dirname "${BASH_SOURCE[0]}")/../.."
	pwd
)"
export DATA_DIR="${DBMS_ROOT}/data"

export META_EXT=".meta"
export DATA_EXT=".data"

export FIELD_DELIMITER=":"

export CURRENT_DB=""
export CURRENT_DB_PATH=""
