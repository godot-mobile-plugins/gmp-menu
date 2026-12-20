#
# © 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#
# Finds and installs GMP Menu updates.
#
# Every GMP plugin bundles the menu into res://addons/GMPShared/menu/, so installing an older plugin
# release can replace a newer menu with an older one. To recover, the menu checks the latest gmp-menu
# release (at most once per FETCH_INTERVAL_SECONDS) and offers to update itself when that release is
# newer and supports the running Godot editor.
#
# Each gmp-menu release has a GmpMenu.json asset describing it: {"version": ..., "min_godot": ...}.

@tool
extends RefCounted

const GmpCatalog := preload("GmpCatalog.gd")

const RELEASES_URL := "https://github.com/godot-mobile-plugins/gmp-menu/releases"
const LATEST_RELEASE_INFO_URL := RELEASES_URL + "/latest/download/GmpMenu.json"
const ARCHIVE_URL_FORMAT := RELEASES_URL + "/download/v%s/GmpMenu-v%s.zip"
const MENU_DIR := "res://addons/GMPShared/menu"
const ARCHIVE_MENU_PREFIX := "res/addons/GMPShared/menu/"
const PLUGIN_CFG_NAME := "plugin.cfg"
const STATE_FILE_NAME := "menu_update.cfg"
const FETCH_INTERVAL_SECONDS := 24 * 60 * 60

const STATE_SECTION := "menu_update"
const LAST_CHECK_KEY := "last_check"
const ETAG_KEY := "etag"
const LATEST_VERSION_KEY := "latest_version"
const LATEST_MIN_GODOT_KEY := "latest_min_godot"

var cache_dir: String


func _init(a_cache_dir: String) -> void:
	cache_dir = a_cache_dir


func get_state_path() -> String:
	return cache_dir.path_join(STATE_FILE_NAME)


## Returns true if the latest release hasn't been checked within FETCH_INTERVAL_SECONDS of [param a_now].
func is_fetch_due(a_now: int) -> bool:
	var __last_check: int = _load_state().get_value(STATE_SECTION, LAST_CHECK_KEY, 0)
	return __last_check <= 0 or __last_check > a_now or a_now - __last_check >= FETCH_INTERVAL_SECONDS


## Returns the HTTP request headers for fetching the latest release info.
func get_request_headers() -> PackedStringArray:
	var __headers: PackedStringArray = []
	var __etag: String = _load_state().get_value(STATE_SECTION, ETAG_KEY, "")
	if not __etag.is_empty():
		__headers.append("If-None-Match: %s" % __etag)
	return __headers


## Handles the response to a latest release info request made at [param a_now].
## Returns true if the known latest release changed.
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

	if a_response_code == 404:  # The latest release has no GmpMenu.json (released before 2.0)
		__state.set_value(STATE_SECTION, LAST_CHECK_KEY, a_now)
		_save_state(__state)
		return false

	if a_response_code != 200:
		return false

	__state.set_value(STATE_SECTION, LAST_CHECK_KEY, a_now)
	var __info: Dictionary = parse_release_info(a_body.get_string_from_utf8())
	if __info.is_empty():
		push_warning("GMP Addon: The latest GMP Menu release info is not valid.")
		_save_state(__state)
		return false

	var __changed: bool = (
		__state.get_value(STATE_SECTION, LATEST_VERSION_KEY, "") != __info.version
		or __state.get_value(STATE_SECTION, LATEST_MIN_GODOT_KEY, "") != __info.min_godot
	)
	__state.set_value(STATE_SECTION, LATEST_VERSION_KEY, __info.version)
	__state.set_value(STATE_SECTION, LATEST_MIN_GODOT_KEY, __info.min_godot)
	__state.set_value(STATE_SECTION, ETAG_KEY, GmpCatalog.get_header(a_headers, "ETag"))
	_save_state(__state)
	return __changed


## Returns the latest known release as {"version": ..., "min_godot": ...}, or {} if none is known yet.
func get_latest_release() -> Dictionary:
	var __state: ConfigFile = _load_state()
	var __version: String = __state.get_value(STATE_SECTION, LATEST_VERSION_KEY, "")
	if __version.is_empty():
		return {}
	return {"version": __version, "min_godot": __state.get_value(STATE_SECTION, LATEST_MIN_GODOT_KEY, "")}


## Returns the version to update to, or "" if the latest release isn't newer than
## [param a_installed_version] or doesn't support [param a_editor_version].
func get_available_update(a_installed_version: String, a_editor_version: String) -> String:
	var __latest: Dictionary = get_latest_release()
	if __latest.is_empty():
		return ""
	if GmpCatalog.compare_versions(__latest.version, a_installed_version) <= 0:
		return ""
	if not __latest.min_godot.is_empty() and GmpCatalog.compare_versions(a_editor_version, __latest.min_godot) < 0:
		return ""
	return __latest.version


## Parses GmpMenu.json. Returns {} unless it has a version and a min_godot.
static func parse_release_info(a_text: String) -> Dictionary:
	var __json := JSON.new()
	if __json.parse(a_text) != OK or typeof(__json.get_data()) != TYPE_DICTIONARY:
		return {}
	var __data: Dictionary = __json.get_data()
	var __version: String = str(__data.get("version", ""))
	var __min_godot: String = str(__data.get("min_godot", ""))
	if not _is_version(__version) or not _is_version(__min_godot):
		return {}
	return {"version": __version, "min_godot": __min_godot}


static func get_archive_url(a_version: String) -> String:
	return ARCHIVE_URL_FORMAT % [a_version, a_version]


## Returns the running editor's version, e.g. "4.8" or "4.8.1".
static func get_editor_version() -> String:
	var __info: Dictionary = Engine.get_version_info()
	var __version: String = "%d.%d" % [__info.major, __info.minor]
	if __info.patch > 0:
		__version += ".%d" % __info.patch
	return __version


## Returns the version in the plugin.cfg of the menu in [param a_menu_dir], or "" if it can't be read.
static func get_installed_version(a_menu_dir: String = MENU_DIR) -> String:
	var __config := ConfigFile.new()
	if __config.load(a_menu_dir.path_join(PLUGIN_CFG_NAME)) != OK:
		return ""
	return str(__config.get_value("plugin", "version", ""))


## Returns the version of the GMP Menu bundled in the archive open in [param a_reader]
## (a plugin or GMP Menu release zip), or "" if it doesn't contain one.
static func get_archive_menu_version(a_reader: ZIPReader) -> String:
	var __cfg_path: String = ARCHIVE_MENU_PREFIX + PLUGIN_CFG_NAME
	if not a_reader.file_exists(__cfg_path):
		return ""
	var __config := ConfigFile.new()
	if __config.parse(a_reader.read_file(__cfg_path).get_string_from_utf8()) != OK:
		return ""
	return str(__config.get_value("plugin", "version", ""))


## Returns true if the GMP Menu bundled in a plugin archive should be installed over the menu in
## [param a_menu_dir], i.e. it is newer or no menu is installed. Keeps plugin installs from
## downgrading the menu.
static func should_install_archive_menu(a_reader: ZIPReader, a_menu_dir: String = MENU_DIR) -> bool:
	var __installed: String = get_installed_version(a_menu_dir)
	if __installed.is_empty():
		return true
	var __bundled: String = get_archive_menu_version(a_reader)
	return not __bundled.is_empty() and GmpCatalog.compare_versions(__bundled, __installed) > 0


## Installs the GMP Menu from the release archive at [param a_zip_path] into [param a_menu_dir].
## Only the archive's menu files are written.
static func install_archive(a_zip_path: String, a_menu_dir: String = MENU_DIR) -> Error:
	var __reader := ZIPReader.new()
	var __err: Error = __reader.open(a_zip_path)
	if __err != OK:
		return __err

	if get_archive_menu_version(__reader).is_empty():
		__reader.close()
		return ERR_FILE_CORRUPT  # Not a GMP Menu archive

	for __path in __reader.get_files():
		if not __path.begins_with(ARCHIVE_MENU_PREFIX) or __path.ends_with("/"):
			continue
		var __relative: String = __path.substr(ARCHIVE_MENU_PREFIX.length())
		if __relative.is_empty() or ".." in __relative.split("/"):
			continue
		var __target: String = a_menu_dir.path_join(__relative)
		DirAccess.make_dir_recursive_absolute(__target.get_base_dir())
		var __file: FileAccess = FileAccess.open(__target, FileAccess.WRITE)
		if __file == null:
			__err = FileAccess.get_open_error()
			break
		__file.store_buffer(__reader.read_file(__path))
		__file.close()

	__reader.close()
	return __err


static func _is_version(a_text: String) -> bool:
	var __regex := RegEx.create_from_string("^[0-9]+(\\.[0-9]+)*$")
	return __regex.search(a_text) != null


func _load_state() -> ConfigFile:
	var __state := ConfigFile.new()
	if FileAccess.file_exists(get_state_path()):
		__state.load(get_state_path())
	return __state


func _save_state(a_state: ConfigFile) -> void:
	if DirAccess.make_dir_recursive_absolute(cache_dir) == OK:
		a_state.save(get_state_path())
