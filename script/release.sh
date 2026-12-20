#!/bin/bash
#
# © 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#
# Builds the GMP Menu archive and creates a draft GitHub release v<version> with it attached.
# The release notes list the closed issues of the milestone named after the version.
# Requires the GitHub CLI (gh), signed in with permission to create releases.

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT_DIR=$(cd "$SCRIPT_DIR/.." && pwd)
RELEASE_DIR="$ROOT_DIR/release"

expected_version=""
do_dry_run=false


function display_help()
{
	echo
	echo "Builds the GMP Menu archive and creates a draft GitHub release for it."
	echo
	echo "Syntax:"
	echo "	$0 [-e <version>|h|n]"
	echo
	echo "Options:"
	echo "	e	fail unless pluginVersion in config/plugin.properties equals <version>"
	echo "		(the workflow passes the milestone title)"
	echo "	h	display usage information"
	echo "	n	dry run: build the archive and print the release notes without creating the release"
	echo
	echo "Examples:"
	echo "	* create a draft release for the current pluginVersion"
	echo "		$> $0"
	echo
	echo "	* check that pluginVersion is 1.1, then create the draft release"
	echo "		$> $0 -e 1.1"
	echo
}


function fail()
{
	echo "Error: $*" >&2
	exit 1
}


function milestone_issue_lines()
{
	local __version=$1
	local __lines

	# A missing milestone isn't an error: the release can still be created
	if ! __lines=$(gh issue list \
		--milestone "$__version" \
		--state closed \
		--limit 200 \
		--json number,title \
		--jq '.[] | "- #\(.number) \(.title)"' 2>&1); then
		echo "Warning: couldn't list the issues of milestone '$__version': $__lines" >&2
		__lines=""
	fi

	if [[ -z "$__lines" ]]; then
		__lines="- (No closed issues in milestone $__version)"
	fi

	echo "$__lines"
}


function check_release_does_not_exist()
{
	local __tag=$1
	local __output

	if __output=$(gh release view "$__tag" --json tagName 2>&1); then
		fail "a release for '$__tag' already exists."
	elif [[ "$__output" != *"release not found"* ]]; then
		fail "couldn't check for an existing '$__tag' release: $__output"
	fi
}


# gh finds the GitHub repository from the git checkout, so run from the repository root
cd "$ROOT_DIR"

while getopts "e:hn" option; do
	case $option in
		e)
			expected_version=$OPTARG
			;;
		h)
			display_help
			exit 0
			;;
		n)
			do_dry_run=true
			;;
		*)
			display_help
			exit 1
			;;
	esac
done

plugin_version=$("$SCRIPT_DIR/build.sh" -p)
tag_name="v$plugin_version"
echo "Plugin version: $plugin_version"

if [[ -n "$expected_version" && "$plugin_version" != "$expected_version" ]]; then
	fail "pluginVersion '$plugin_version' in config/plugin.properties doesn't match the expected version" \
		"'$expected_version'. Update pluginVersion or use a milestone named '$plugin_version'."
fi

command -v gh > /dev/null || fail "the GitHub CLI (gh) is required."

if [[ "$do_dry_run" == false ]]; then
	check_release_does_not_exist "$tag_name"
fi

"$SCRIPT_DIR/build.sh" -c
archive="$RELEASE_DIR/GmpMenu-$tag_name.zip"

notes="## New in this release:

$(milestone_issue_lines "$plugin_version")"

if [[ "$do_dry_run" == true ]]; then
	echo
	echo "Dry run: would create draft release '$tag_name' titled 'GMP Menu $tag_name' with $archive" \
		"and $RELEASE_DIR/GmpMenu.json"
	echo "---"
	echo "$notes"
	exit 0
fi

# GmpMenu.json lets installed menus find this release and check its minimum Godot version
gh release create "$tag_name" \
	--draft \
	--title "GMP Menu $tag_name" \
	--notes "$notes" \
	"$archive" \
	"$RELEASE_DIR/GmpMenu.json"

echo "Created draft release '$tag_name'."
