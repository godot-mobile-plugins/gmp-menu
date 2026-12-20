#!/usr/bin/env python3
#
# © 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#
"""Updates the plugin versions in src/gmp.json and the README plugin table from plugin releases.

Plugin names, directories, descriptions, authors, repositories and sponsorship links stay hand-written
in src/gmp.json. For each plugin, this script reads the GitHub releases of its repository and rebuilds
its "versions" list:

- A release's Godot range and platforms come from its gmp-release.json asset, e.g.
  {"version": "6.1", "min_godot": "4.8", "android": true, "ios": true, "multi": true}
  ("max_godot" is optional). Without that asset, the existing catalog entry for the release is kept,
  with its platform flags taken from the release's -Android-/-iOS-/-Multi- archives.
- Releases newer than the newest catalog entry that have neither are reported, so they can be added.
- Only the newest release for each minimum Godot version is listed (newest first). Every entry except
  the newest gets a "max_godot", if it has none: the latest stable Godot release below the next
  entry's "min_godot".

If the plugins changed, the catalog "version" (read by GMP Menu 1.0) is raised, e.g. 1.3 -> 1.4.
"""

import argparse
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
CATALOG_PATH = ROOT_DIR / "src" / "gmp.json"
README_PATH = ROOT_DIR / "README.md"
README_CONFIG_PATH = ROOT_DIR / "config" / "readme_table.json"
RELEASE_INFO_ASSET = "gmp-release.json"
GODOT_BUILDS_REPO = "godotengine/godot-builds"
TABLE_START = "<!-- PLUGIN-TABLE-START -->"
TABLE_END = "<!-- PLUGIN-TABLE-END -->"
PLATFORMS = (("ios", "iOS"), ("android", "Android"), ("multi", "Multi"))
VERSION_PATTERN = re.compile(r"^[0-9]+(\.[0-9]+)*$")
GODOT_STABLE_TAG = re.compile(r"^([0-9]+(?:\.[0-9]+)*)-stable$")


# -- Versions -------------------------------------------------------------------------------------


def version_key(version):
    return tuple(int(part) for part in version.split("."))


def is_version(text):
    return isinstance(text, str) and bool(VERSION_PATTERN.match(text))


def bump_version(version):
    """Raises the last part of a version: 1.3 -> 1.4."""
    parts = version.split(".")
    parts[-1] = str(int(parts[-1]) + 1)
    return ".".join(parts)


def latest_godot_below(godot_versions, limit):
    """Returns the latest stable Godot version lower than limit, or None."""
    lower = [v for v in godot_versions if version_key(v) < version_key(limit)]
    return max(lower, key=version_key) if lower else None


# -- Merging releases into the catalog ------------------------------------------------------------


def platforms_from_assets(directory, version, asset_names):
    """Returns {"android": bool, "ios": bool, "multi": bool} from a release's archive names."""
    return {
        key: f"{directory}-{label}-v{version}.zip" in asset_names
        for key, label in PLATFORMS
    }


def parse_release_info(data, version):
    """Validates a gmp-release.json object. Returns a catalog version entry, or None."""
    if not isinstance(data, dict) or str(data.get("version")) != version or not is_version(data.get("min_godot")):
        return None
    if "max_godot" in data and not is_version(data["max_godot"]):
        return None
    if not all(isinstance(data.get(key), bool) for key, _ in PLATFORMS):
        return None
    entry = {"version": version, "min_godot": data["min_godot"]}
    if "max_godot" in data:
        entry["max_godot"] = data["max_godot"]
    entry.update((key, data[key]) for key, _ in PLATFORMS)
    return entry


def merge_versions(plugin, releases, godot_versions):
    """Builds the versions list for one plugin.

    releases: [{"version", "assets": [names], "info": gmp-release.json object or None}]
    Returns (versions, warnings).
    """
    existing = {entry["version"]: entry for entry in plugin.get("versions", [])}
    newest_existing = max(existing, key=version_key) if existing else None
    entries, warnings = [], []

    for release in releases:
        version = release["version"]
        entry = None
        if release.get("info") is not None:
            entry = parse_release_info(release["info"], version)
            if entry is None:
                warnings.append(f"{plugin['name']} v{version}: {RELEASE_INFO_ASSET} is not valid; ignored")
        if entry is None and version in existing:
            entry = dict(existing[version])
            entry.update(platforms_from_assets(plugin["directory"], version, release["assets"]))
        if entry is None:
            if newest_existing is None or version_key(version) > version_key(newest_existing):
                warnings.append(
                    f"{plugin['name']} v{version} isn't in the catalog and has no {RELEASE_INFO_ASSET}; "
                    "add it to src/gmp.json by hand"
                )
            continue
        if not any(entry[key] for key, _ in PLATFORMS):
            warnings.append(f"{plugin['name']} v{version} has no platform archives; skipped")
            continue
        entries.append(entry)

    # Keep the newest release for each minimum Godot version, newest first
    newest_per_min = {}
    for entry in entries:
        current = newest_per_min.get(entry["min_godot"])
        if current is None or version_key(entry["version"]) > version_key(current["version"]):
            newest_per_min[entry["min_godot"]] = entry
    versions = sorted(newest_per_min.values(), key=lambda e: version_key(e["version"]), reverse=True)

    # Cap every entry but the newest at the latest Godot release below the next entry's minimum
    for newer, older in zip(versions, versions[1:]):
        if "max_godot" not in older and godot_versions:
            limit = latest_godot_below(godot_versions, newer["min_godot"])
            if limit is not None:
                older["max_godot"] = limit

    return [normalize_entry(entry) for entry in versions], warnings


def normalize_entry(entry):
    """Orders an entry's keys like the hand-written catalog."""
    ordered = {"version": entry["version"], "min_godot": entry["min_godot"]}
    if "max_godot" in entry:
        ordered["max_godot"] = entry["max_godot"]
    ordered.update((key, entry[key]) for key, _ in PLATFORMS)
    return ordered


def update_catalog(catalog, releases_by_key, godot_versions):
    """Returns (updated catalog, warnings). releases_by_key maps plugin keys to release lists."""
    updated, warnings = {"version": catalog["version"]}, []
    for key, plugin in catalog.items():
        if key == "version":
            continue
        plugin = dict(plugin)
        if key in releases_by_key:
            plugin["versions"], plugin_warnings = merge_versions(plugin, releases_by_key[key], godot_versions)
            warnings.extend(plugin_warnings)
        updated[key] = plugin

    if any(updated[key] != catalog[key] for key in catalog if key != "version"):
        updated["version"] = bump_version(catalog["version"])
    return updated, warnings


# -- README table ---------------------------------------------------------------------------------


def repo_path(repository_url):
    return repository_url.rstrip("/").removeprefix("https://github.com/")


def table_row(title, repository, android, ios):
    path = repo_path(repository)
    icon = f'<img src="https://raw.githubusercontent.com/{path}/main/addon/src/main/icon.png" width="20">'
    stars = (
        f'<a href="{repository}/stargazers"><img src="https://img.shields.io/github/stars/{path}'
        '?style=plastic&label=%20" /></a>'
    )
    mark = lambda supported: "✅" if supported else "❌"  # noqa: E731
    return f"| {icon} | [{title}]({repository}) | {mark(android)} | {mark(ios)} | {stars} |"


def build_table(catalog, config):
    titles = config.get("titles", {})
    lines = [
        "| ✦ | Plugin | Android | iOS | Stars |",
        "| :--- | :--- | :---: | :---: | :---: |",
    ]
    for key, plugin in catalog.items():
        if key == "version":
            continue
        title = titles.get(key, plugin["name"].removesuffix(" Plugin"))
        newest = plugin["versions"][0] if plugin.get("versions") else {}
        lines.append(table_row(title, plugin["repository"], newest.get("android"), newest.get("ios")))
    for row in config.get("extra_rows", []):
        lines.append(table_row(row["title"], row["repository"], row.get("android"), row.get("ios")))
    return "\n".join(lines)


def update_readme(readme, table):
    start, end = readme.find(TABLE_START), readme.find(TABLE_END)
    if start == -1 or end == -1 or end < start:
        raise ValueError(f"README.md must contain {TABLE_START} and {TABLE_END}")
    return readme[: start + len(TABLE_START)] + "\n" + table + "\n" + readme[end:]


# -- GitHub ---------------------------------------------------------------------------------------


def github_token():
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token:
        return token
    try:
        return subprocess.run(["gh", "auth", "token"], capture_output=True, text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return None


class GitHub:
    def __init__(self, token):
        self.token = token

    def get(self, url, accept="application/vnd.github+json"):
        request = urllib.request.Request(url, headers={"Accept": accept, "User-Agent": "gmp-menu-update-catalog"})
        if self.token:
            request.add_header("Authorization", f"Bearer {self.token}")
        with urllib.request.urlopen(request, timeout=30) as response:
            return response.read()

    def releases(self, repo, max_pages=3):
        releases = []
        for page in range(1, max_pages + 1):
            batch = json.loads(self.get(f"https://api.github.com/repos/{repo}/releases?per_page=100&page={page}"))
            releases.extend(batch)
            if len(batch) < 100:
                break
        return releases

    def plugin_releases(self, repo):
        """Returns the published, non-prerelease releases with a version tag."""
        result = []
        for release in self.releases(repo):
            version = release["tag_name"].removeprefix("v")
            if release["draft"] or release["prerelease"] or not is_version(version):
                continue
            assets = {asset["name"]: asset for asset in release["assets"]}
            info = None
            if RELEASE_INFO_ASSET in assets:
                try:
                    info = json.loads(self.get(assets[RELEASE_INFO_ASSET]["url"], accept="application/octet-stream"))
                except (urllib.error.URLError, ValueError):
                    info = "invalid"
            result.append({"version": version, "assets": list(assets), "info": info})
        return result

    def godot_versions(self):
        versions = set()
        for release in self.releases(GODOT_BUILDS_REPO):
            match = GODOT_STABLE_TAG.match(release["tag_name"])
            if match:
                versions.add(match.group(1))
        return sorted(versions, key=version_key)


# -- Main -----------------------------------------------------------------------------------------


def write_json(path, data):
    path.write_text(json.dumps(data, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="report changes without writing files")
    args = parser.parse_args(argv)

    catalog = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
    config = json.loads(README_CONFIG_PATH.read_text(encoding="utf-8"))
    github = GitHub(github_token())

    try:
        godot_versions = github.godot_versions()
        releases_by_key = {
            key: github.plugin_releases(repo_path(plugin["repository"]))
            for key, plugin in catalog.items()
            if key != "version"
        }
    except urllib.error.URLError as error:
        print(f"Error: could not read releases from GitHub: {error}", file=sys.stderr)
        return 1

    updated, warnings = update_catalog(catalog, releases_by_key, godot_versions)
    readme = README_PATH.read_text(encoding="utf-8")
    updated_readme = update_readme(readme, build_table(updated, config))

    for warning in warnings:
        print(f"Warning: {warning}")

    changes = []
    for key, plugin in updated.items():
        if key != "version" and plugin != catalog.get(key):
            before = [v["version"] for v in catalog[key].get("versions", [])]
            after = [v["version"] for v in plugin["versions"]]
            changes.append(f"{plugin['name']}: {', '.join(before)} -> {', '.join(after)}")
    if updated_readme != readme:
        changes.append("README plugin table")

    if not changes:
        print("Catalog and README are up to date.")
        return 0

    print("Changes:")
    for change in changes:
        print(f"  - {change}")
    if updated["version"] != catalog["version"]:
        print(f"Catalog version: {catalog['version']} -> {updated['version']}")

    if not args.dry_run:
        write_json(CATALOG_PATH, updated)
        README_PATH.write_text(updated_readme, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
