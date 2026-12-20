#!/usr/bin/env python3
#
# © 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#
"""Validates the plugin catalog source (src/gmp.json) and builds the published catalog.

The published catalog is the source plus:
- "schema": the catalog format version (SCHEMA). Menus ignore catalogs with a schema they don't support.
- "version": assigned at build time from the UTC date and time (YYYY.MM.DD.HHMMSS), so every
  published catalog has a strictly higher version than the ones before it.

src/gmp.json itself stays in the format GMP Menu 1.0 reads (no "schema" key, a hand-set "version"),
because menus up to 1.0 download it directly from the main branch.
"""

import argparse
import datetime
import json
import re
import sys
from pathlib import Path

SCHEMA = 1
ROOT_DIR = Path(__file__).resolve().parent.parent
DEFAULT_SOURCE = ROOT_DIR / "src" / "gmp.json"

KEY_PATTERN = re.compile(r"^[a-z0-9_]+$")
VERSION_PATTERN = re.compile(r"^[0-9]+(\.[0-9]+)*$")
PLUGIN_STRING_FIELDS = ("name", "directory", "repository")
PLATFORM_FIELDS = ("android", "ios", "multi")
RESERVED_KEYS = ("version", "schema")


def validate(catalog):
    """Returns a list of problems with the catalog source; empty if it is valid."""
    if not isinstance(catalog, dict):
        return ["the catalog must be a JSON object"]

    problems = []
    if "schema" in catalog:
        problems.append(
            "'schema' must not be in src/gmp.json: menus up to 1.0 read this file and would treat it "
            "as a plugin. build_catalog.py adds it to the published catalog."
        )
    if not isinstance(catalog.get("version"), str) or not VERSION_PATTERN.match(catalog["version"]):
        problems.append("'version' must be a version string such as \"1.3\"")

    plugin_keys = [key for key in catalog if key not in RESERVED_KEYS]
    if not plugin_keys:
        problems.append("the catalog must list at least one plugin")

    for key in plugin_keys:
        plugin = catalog[key]
        if not KEY_PATTERN.match(key):
            problems.append(f"plugin key '{key}' must be lower_snake_case")
        if not isinstance(plugin, dict):
            problems.append(f"'{key}' must be an object")
            continue
        for field in PLUGIN_STRING_FIELDS:
            if not isinstance(plugin.get(field), str) or not plugin[field]:
                problems.append(f"'{key}.{field}' must be a non-empty string")
        versions = plugin.get("versions")
        if not isinstance(versions, list) or not versions:
            problems.append(f"'{key}.versions' must be a non-empty list")
            continue
        for index, version in enumerate(versions):
            where = f"'{key}.versions[{index}]'"
            if not isinstance(version, dict):
                problems.append(f"{where} must be an object")
                continue
            for field in ("version", "min_godot"):
                if not isinstance(version.get(field), str) or not VERSION_PATTERN.match(version[field]):
                    problems.append(f"{where}.{field} must be a version string")
            if "max_godot" in version and (
                not isinstance(version["max_godot"], str) or not VERSION_PATTERN.match(version["max_godot"])
            ):
                problems.append(f"{where}.max_godot must be a version string")
            for field in PLATFORM_FIELDS:
                if not isinstance(version.get(field), bool):
                    problems.append(f"{where}.{field} must be true or false")
            if not any(version.get(field) is True for field in PLATFORM_FIELDS):
                problems.append(f"{where} must be available for at least one platform")

    return problems


def build(catalog, version):
    """Returns the published catalog: schema and version first, then the plugins in source order."""
    published = {"schema": SCHEMA, "version": version}
    published.update((key, value) for key, value in catalog.items() if key not in RESERVED_KEYS)
    return published


def build_version(now=None):
    now = now or datetime.datetime.now(datetime.timezone.utc)
    return now.strftime("%Y.%m.%d.%H%M%S")


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE, help="catalog source (default: src/gmp.json)")
    parser.add_argument("--output", type=Path, help="where to write the published catalog")
    parser.add_argument("--version", help="catalog version to assign (default: the current UTC date and time)")
    parser.add_argument("--check", action="store_true", help="only validate the source")
    args = parser.parse_args(argv)

    if not args.check and args.output is None:
        parser.error("--output is required unless --check is given")
    if args.version is not None and not VERSION_PATTERN.match(args.version):
        parser.error(f"--version '{args.version}' is not a version string")

    try:
        catalog = json.loads(args.source.read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        print(f"Error: could not read {args.source}: {error}", file=sys.stderr)
        return 1

    problems = validate(catalog)
    if problems:
        print(f"Error: {args.source} is not a valid catalog:", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1

    if args.check:
        print(f"{args.source} is valid ({len(catalog) - 1} plugins)")
        return 0

    published = build(catalog, args.version or build_version())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(published, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Created {args.output} (schema {SCHEMA}, version {published['version']})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
