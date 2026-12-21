#!/bin/bash
#
# © 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#
# Builds the GMP Menu release archive release/GmpMenu-v<version>.zip from src/.
# The archive keeps the layout plugins expect: res/addons/GMPShared/menu/...
# The repository's LICENSE is bundled in the menu folder, as the Godot Asset Store requires.
# Also writes release/GmpMenu.json ({"version", "min_godot"}), which menus read from the latest
# release to find updates.

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT_DIR=$(cd "$SCRIPT_DIR/.." && pwd)
SRC_DIR="$ROOT_DIR/src"
CONFIG_FILE="$ROOT_DIR/config/plugin.properties"
LICENSE_FILE="$ROOT_DIR/LICENSE"
RELEASE_DIR="$ROOT_DIR/release"
ARCHIVE_PREFIX="res/addons/GMPShared/menu"
REQUIRED_FILES=("plugin.cfg" "GmpMenu.gd" "gmp.json")
ARCHIVE_FILES=("${REQUIRED_FILES[@]}" "LICENSE")

do_clean=false
do_print_version=false


function display_help()
{
	echo
	echo "Builds the GMP Menu release archive release/GmpMenu-v<version>.zip from src/."
	echo
	echo "Syntax:"
	echo "	$0 [-c|h|p]"
	echo
	echo "Options:"
	echo "	c	remove existing release archives before building"
	echo "	h	display usage information"
	echo "	p	print the plugin version from config/plugin.properties and exit"
	echo
}


function fail()
{
	echo "Error: $*" >&2
	exit 1
}


function read_version_property()
{
	local __name=$1
	[[ -f "$CONFIG_FILE" ]] || fail "'$CONFIG_FILE' not found."

	local __version
	__version=$(grep "^$__name=" "$CONFIG_FILE" | head -n 1 | cut -d'=' -f2- | tr -d '\r[:space:]')
	[[ -n "$__version" ]] || fail "$__name is not set in '$CONFIG_FILE'."
	[[ "$__version" =~ ^[0-9]+(\.[0-9]+)*$ ]] || fail "$__name '$__version' is not a version number like 1.1."

	echo "$__version"
}


function validate_sources()
{
	[[ -d "$SRC_DIR" ]] || fail "'$SRC_DIR' directory not found."

	local __file
	for __file in "${REQUIRED_FILES[@]}"; do
		[[ -f "$SRC_DIR/$__file" ]] || fail "'src/$__file' is missing."
	done

	[[ -f "$LICENSE_FILE" ]] || fail "'LICENSE' is missing."

	python3 "$SCRIPT_DIR/build_catalog.py" --check --source "$SRC_DIR/gmp.json" > /dev/null \
		|| fail "'src/gmp.json' is not a valid catalog."
}


function build_archive()
{
	local __version=$1
	local __archive="$RELEASE_DIR/GmpMenu-v$__version.zip"
	local __stage
	__stage=$(mktemp -d)
	# shellcheck disable=SC2064  # expand now: the variable is local
	trap "rm -rf '$__stage'" EXIT

	mkdir -p "$__stage/$ARCHIVE_PREFIX"
	cp -R "$SRC_DIR/." "$__stage/$ARCHIVE_PREFIX/"
	cp "$LICENSE_FILE" "$__stage/$ARCHIVE_PREFIX/LICENSE"

	# Bundle the published form of the catalog (with schema and a build-time version)
	python3 "$SCRIPT_DIR/build_catalog.py" --source "$SRC_DIR/gmp.json" \
		--output "$__stage/$ARCHIVE_PREFIX/gmp.json" > /dev/null \
		|| fail "could not build the catalog."

	# Fill in the version; perl behaves the same on macOS and Linux, unlike sed -i
	find "$__stage/$ARCHIVE_PREFIX" -type f -exec perl -pi -e "s/\\@version\\@/$__version/g" {} +
	if grep -rq '@version@' "$__stage/$ARCHIVE_PREFIX"; then
		fail "'@version@' was not replaced in every file."
	fi

	mkdir -p "$RELEASE_DIR"
	rm -f "$__archive"
	(cd "$__stage" && zip -q -r -X "$__archive" res)

	verify_archive "$__archive"
	echo "Created $__archive (version $__version)"
}


function write_release_info()
{
	local __version=$1
	local __min_godot=$2
	local __info="$RELEASE_DIR/GmpMenu.json"

	printf '{\n\t"version": "%s",\n\t"min_godot": "%s"\n}\n' "$__version" "$__min_godot" > "$__info"
	echo "Created $__info (min Godot $__min_godot)"
}


function verify_archive()
{
	local __archive=$1
	local __listing
	__listing=$(unzip -Z1 "$__archive")

	local __file
	for __file in "${ARCHIVE_FILES[@]}"; do
		grep -qx "$ARCHIVE_PREFIX/$__file" <<< "$__listing" || fail "'$ARCHIVE_PREFIX/$__file' is missing from the archive."
	done

	# Only the menu folder and its parent folders may be in the archive
	if grep -Ev "^(res/|res/addons/|res/addons/GMPShared/)\$|^$ARCHIVE_PREFIX/" <<< "$__listing"; then
		fail "the archive contains files outside '$ARCHIVE_PREFIX/'."
	fi
}


while getopts "chp" option; do
	case $option in
		c)
			do_clean=true
			;;
		h)
			display_help
			exit 0
			;;
		p)
			do_print_version=true
			;;
		*)
			display_help
			exit 1
			;;
	esac
done

plugin_version=$(read_version_property pluginVersion)
min_godot_version=$(read_version_property minGodotVersion)

if [[ "$do_print_version" == true ]]; then
	echo "$plugin_version"
	exit 0
fi

if [[ "$do_clean" == true ]]; then
	rm -rf "$RELEASE_DIR"
fi

validate_sources
build_archive "$plugin_version"
write_release_info "$plugin_version" "$min_godot_version"
