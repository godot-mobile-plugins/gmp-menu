#
# © 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#
# Chooses the plugin catalog (gmp.json) the menu shows, and caches downloaded catalogs.
#
# The catalog bundled with the menu (res://addons/GMPShared/menu/gmp.json) is never modified; it is
# the offline fallback. Downloaded catalogs are cached in a folder outside the project (the editor
# data folder), shared by all projects. The menu uses whichever of the two has the higher version.
#
# The remote catalog is checked at most once per FETCH_INTERVAL_SECONDS, with the ETag of the last
# download so that an unchanged catalog isn't downloaded again.
#
# Catalogs carry a "schema" (format version). A catalog whose schema is higher than SUPPORTED_SCHEMA
# needs a newer menu, so it is ignored. Catalogs without a schema use the original format (schema 1).

@tool
extends RefCounted

## Published by the gmp-menu "Publish Catalog" workflow whenever the catalog changes
const CATALOG_URL := "https://github.com/godot-mobile-plugins/gmp-menu/releases/download/catalog/gmp.json"
const BUNDLED_CATALOG_PATH := "res://addons/GMPShared/menu/gmp.json"
const CACHE_FILE_NAME := "gmp.json"
const STATE_FILE_NAME := "catalog_state.cfg"
const FETCH_INTERVAL_SECONDS := 24 * 60 * 60
const VERSION_KEY := "version"
const SCHEMA_KEY := "schema"
const SUPPORTED_SCHEMA := 1

const STATE_SECTION := "catalog"
const LAST_CHECK_KEY := "last_check"
const ETAG_KEY := "etag"

var bundled_catalog_path: String
var cache_dir: String


func _init(a_cache_dir: String, a_bundled_catalog_path: String = BUNDLED_CATALOG_PATH) -> void:
	cache_dir = a_cache_dir
	bundled_catalog_path = a_bundled_catalog_path


func get_cache_path() -> String:
	return cache_dir.path_join(CACHE_FILE_NAME)


func get_state_path() -> String:
	return cache_dir.path_join(STATE_FILE_NAME)


## Returns the catalog to show: the bundled or the cached one, whichever has the higher version.
## Returns an empty Dictionary if neither can be read.
func load_catalog() -> Dictionary:
	var __bundled: Dictionary = read_catalog(bundled_catalog_path)
	var __cached: Dictionary = read_catalog(get_cache_path())

	if __cached.is_empty():
		if __bundled.is_empty():
			push_error("GMP Addon: Could not read the plugin catalog at %s" % bundled_catalog_path)
		return __bundled

	if __bundled.is_empty() or compare_versions(get_catalog_version(__cached), get_catalog_version(__bundled)) > 0:
		return __cached

	return __bundled


## Returns true if the remote catalog hasn't been checked within FETCH_INTERVAL_SECONDS of [param a_now].
func is_fetch_due(a_now: int) -> bool:
	var __last_check: int = _load_state().get_value(STATE_SECTION, LAST_CHECK_KEY, 0)
	return __last_check <= 0 or __last_check > a_now or a_now - __last_check >= FETCH_INTERVAL_SECONDS


## Returns the HTTP request headers for fetching the remote catalog.
func get_request_headers() -> PackedStringArray:
	var __headers: PackedStringArray = []
	var __etag: String = _load_state().get_value(STATE_SECTION, ETAG_KEY, "")
	if not __etag.is_empty():
		__headers.append("If-None-Match: %s" % __etag)
	return __headers


## Handles the response to a catalog request made at [param a_now].
## Caches the downloaded catalog if it is valid and newer than the one in use.
## Returns true if the cached catalog was replaced, i.e. the menu should reload.
func handle_response(
	a_now: int, a_result: int, a_response_code: int, a_headers: PackedStringArray, a_body: PackedByteArray
) -> bool:
	if a_result != HTTPRequest.RESULT_SUCCESS:
		return false  # Network error: try again on the next editor start

	var __state: ConfigFile = _load_state()

	if a_response_code == 304:  # Not modified
		__state.set_value(STATE_SECTION, LAST_CHECK_KEY, a_now)
		_save_state(__state)
		return false

	if a_response_code != 200:
		return false

	__state.set_value(STATE_SECTION, LAST_CHECK_KEY, a_now)

	var __text: String = a_body.get_string_from_utf8()
	var __remote: Dictionary = parse_catalog(__text)
	if __remote.is_empty():
		# Don't keep the ETag either, so that a menu that can read this catalog still downloads it
		if is_newer_schema(_parse_json_object(__text)):
			push_warning("GMP Addon: The latest plugin catalog needs a newer GMP Menu; keeping the current one.")
		else:
			push_warning("GMP Addon: The downloaded plugin catalog is not valid; keeping the current one.")
		_save_state(__state)
		return false

	var __etag: String = get_header(a_headers, "ETag")
	if not __etag.is_empty():
		__state.set_value(STATE_SECTION, ETAG_KEY, __etag)

	var __updated: bool = false
	var __current: Dictionary = load_catalog()
	if __current.is_empty() or compare_versions(get_catalog_version(__remote), get_catalog_version(__current)) > 0:
		__updated = _write_cache(__text)
		if not __updated:
			# Don't keep the ETag of a catalog that couldn't be cached, or it would never be downloaded again
			__state.set_value(STATE_SECTION, ETAG_KEY, "")

	_save_state(__state)
	return __updated


## Parses catalog JSON. Returns an empty Dictionary unless it is an object with a version and a
## supported schema.
static func parse_catalog(a_text: String) -> Dictionary:
	var __data: Dictionary = _parse_json_object(a_text)
	if not __data.has(VERSION_KEY) or is_newer_schema(__data):
		return {}
	return __data


## Returns true if [param a_catalog] uses a schema newer than this menu supports.
static func is_newer_schema(a_catalog: Dictionary) -> bool:
	var __schema: Variant = a_catalog.get(SCHEMA_KEY, 1)
	if typeof(__schema) != TYPE_INT and typeof(__schema) != TYPE_FLOAT:
		return true  # Not a number: not a format this menu knows
	return int(__schema) > SUPPORTED_SCHEMA


## Returns true if [param a_key] is a catalog field rather than a plugin.
static func is_metadata_key(a_key: String) -> bool:
	return a_key == VERSION_KEY or a_key == SCHEMA_KEY


## Reads and parses the catalog at [param a_path]. Returns an empty Dictionary if it is missing or invalid.
static func read_catalog(a_path: String) -> Dictionary:
	if not FileAccess.file_exists(a_path):
		return {}
	return parse_catalog(FileAccess.get_file_as_string(a_path))


static func get_catalog_version(a_catalog: Dictionary) -> String:
	return str(a_catalog.get(VERSION_KEY, "0"))


## Compares dotted version strings numerically: returns -1, 0 or 1.
static func compare_versions(a_v1: String, a_v2: String) -> int:
	var __parts1: PackedStringArray = a_v1.split(".")
	var __parts2: PackedStringArray = a_v2.split(".")
	for __i in range(max(__parts1.size(), __parts2.size())):
		# to_int() handles strings like "7-dev3" by returning 7
		var __p1: int = __parts1[__i].to_int() if __i < __parts1.size() else 0
		var __p2: int = __parts2[__i].to_int() if __i < __parts2.size() else 0
		if __p1 != __p2:
			return -1 if __p1 < __p2 else 1
	return 0


## Returns the value of the HTTP header [param a_name] (case-insensitive), or "" if it isn't present.
static func get_header(a_headers: PackedStringArray, a_name: String) -> String:
	var __prefix: String = a_name.to_lower() + ":"
	for __header in a_headers:
		if __header.to_lower().begins_with(__prefix):
			return __header.substr(__prefix.length()).strip_edges()
	return ""


static func _parse_json_object(a_text: String) -> Dictionary:
	var __json := JSON.new()
	if __json.parse(a_text) != OK or typeof(__json.get_data()) != TYPE_DICTIONARY:
		return {}
	return __json.get_data()


func _write_cache(a_text: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(cache_dir) != OK:
		push_warning("GMP Addon: Could not create the catalog cache folder %s" % cache_dir)
		return false

	# Write to a temporary file first so that a failed write never leaves a broken cache
	var __temp_path: String = get_cache_path() + ".tmp"
	var __file: FileAccess = FileAccess.open(__temp_path, FileAccess.WRITE)
	if __file == null:
		push_warning("GMP Addon: Could not write the catalog cache %s" % __temp_path)
		return false
	__file.store_string(a_text)
	__file.close()

	if FileAccess.file_exists(get_cache_path()):
		DirAccess.remove_absolute(get_cache_path())
	if DirAccess.rename_absolute(__temp_path, get_cache_path()) != OK:
		push_warning("GMP Addon: Could not update the catalog cache %s" % get_cache_path())
		return false
	return true


func _load_state() -> ConfigFile:
	var __state := ConfigFile.new()
	if FileAccess.file_exists(get_state_path()):
		__state.load(get_state_path())
	return __state


func _save_state(a_state: ConfigFile) -> void:
	if DirAccess.make_dir_recursive_absolute(cache_dir) == OK:
		a_state.save(get_state_path())
