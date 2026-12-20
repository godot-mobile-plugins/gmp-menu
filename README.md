# GMP Menu

A Godot addon that facilitates management of Godot Mobile Plugins.

**Key Features:**
- View information for all GMP plugins
- Download
- Install
- Update
- Uninstall

## Godot Mobile Plugins

| ✦ | Plugin | Android | iOS | Stars |
| :--- | :--- | :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/godot-sdk-integrations/godot-admob/main/addon/src/main/icon.png" width="20"> | [Admob](https://github.com/godot-sdk-integrations/godot-admob) | ✅ | ✅ | <a href="https://github.com/godot-sdk-integrations/godot-admob/stargazers"><img src="https://img.shields.io/github/stars/godot-sdk-integrations/godot-admob?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-connection-state/main/addon/src/main/icon.png" width="20"> | [Connection State](https://github.com/godot-mobile-plugins/godot-connection-state) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-connection-state/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-connection-state?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-deeplink/main/addon/src/main/icon.png" width="20"> | [Deeplink](https://github.com/godot-mobile-plugins/godot-deeplink) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-deeplink/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-deeplink?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-firebase/main/addon/src/main/icon.png" width="20"> | [Firebase](https://github.com/godot-mobile-plugins/godot-firebase) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-firebase/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-firebase?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-inapp-review/main/addon/src/main/icon.png" width="20"> | [In-App Review](https://github.com/godot-mobile-plugins/godot-inapp-review) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-inapp-review/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-inapp-review?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-native-camera/main/addon/src/main/icon.png" width="20"> | [Native Camera](https://github.com/godot-mobile-plugins/godot-native-camera) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-native-camera/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-native-camera?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-notification-scheduler/main/addon/src/main/icon.png" width="20"> | [Notification Scheduler](https://github.com/godot-mobile-plugins/godot-notification-scheduler) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-notification-scheduler/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-notification-scheduler?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-oauth2/main/addon/src/main/icon.png" width="20"> | [OAuth 2.0](https://github.com/godot-mobile-plugins/godot-oauth2) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-oauth2/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-oauth2?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-qr/main/addon/src/main/icon.png" width="20"> | [QR](https://github.com/godot-mobile-plugins/godot-qr) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-qr/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-qr?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-share/main/addon/src/main/icon.png" width="20"> | [Share](https://github.com/godot-mobile-plugins/godot-share) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-share/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-share?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-vision/main/addon/src/main/icon.png" width="20"> | [Vision](https://github.com/godot-mobile-plugins/godot-vision) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-vision/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-vision?style=plastic&label=%20" /></a> |
| <img src="https://raw.githubusercontent.com/godot-mobile-plugins/godot-plugin-template/main/addon/src/main/icon.png" width="20"> | [Plugin Template](https://github.com/godot-mobile-plugins/godot-plugin-template) | ✅ | ✅ | <a href="https://github.com/godot-mobile-plugins/godot-plugin-template/stargazers"><img src="https://img.shields.io/github/stars/godot-mobile-plugins/godot-plugin-template?style=plastic&label=%20" /></a> |

## Updates

Every GMP plugin bundles the menu, so installing an older plugin release could replace a newer menu with an older one. To prevent that:

- When the menu installs a plugin, it skips the plugin's bundled menu unless it's newer than the installed one.
- Once a day, the menu checks the latest gmp-menu release. If it's newer and supports your Godot version, the GMP menu shows **Update GMP Menu to vX.Y**. Choose it to download and install the update, then restart the editor.

## Plugin catalog

The menu lists the plugins in `gmp.json`, the plugin catalog:

- Every release bundles a copy in `addons/GMPShared/menu/gmp.json`. The menu never changes it, so it doesn't show up as a modified file in your project.
- At most once a day, the menu checks for a newer catalog in the background and caches it in the Godot editor's data folder (`gmp/gmp.json`), shared by all your projects. If the catalog hasn't changed, nothing is downloaded.
- The menu shows whichever of the two catalogs has the higher `version`. Without a network connection, it uses the bundled copy.

### Updating the catalog

Edit `src/gmp.json` and merge the change to `main`. The **Publish Catalog** workflow then:

1. validates it with `script/build_catalog.py`,
2. adds `"schema"` (the catalog format version) and a `"version"` built from the UTC date and time, such as `2026.12.19.120000`, so every published catalog is newer than the last,
3. uploads it to the `catalog` release, where menus download it: `https://github.com/godot-mobile-plugins/gmp-menu/releases/download/catalog/gmp.json`.

Plugin keys must be `lower_snake_case`, and every version needs `version`, `min_godot` and `android`/`ios`/`multi` flags. Check your changes with:

```bash
python3 script/build_catalog.py --check
```

Keep `src/gmp.json` in its current format: GMP Menu 1.0 downloads this file directly from `main` and would treat a `schema` key as a plugin. Raise its `version` (for example `1.3` to `1.4`) when you want 1.0 menus to pick up a change. Menus ignore published catalogs whose `schema` is higher than they support, so a format change needs a new `schema` number and a menu release that reads it.

## Building

`script/build.sh` builds the release archive `release/GmpMenu-v<version>.zip` from `src/`. The version comes from `pluginVersion` in `config/plugin.properties` and replaces `@version@` in the source files. The archive puts the menu under `res/addons/GMPShared/menu/`, the layout plugins download and install.

```bash
./script/build.sh -c    # remove old archives, then build
./script/build.sh -p    # print the version that would be built
```

The build fails if `plugin.cfg`, `GmpMenu.gd` or a valid `gmp.json` is missing. The **Build** workflow runs ShellCheck and the build on every pull request and push to `main`, and uploads the archive as an artifact.

## Releasing

1. Set `pluginVersion` in `config/plugin.properties` to the new version, for example `1.1`.
2. Close the milestone with the same name (`1.1`). The **Draft Release on Milestone Close** workflow then:
   - fails if `pluginVersion` doesn't match the milestone title,
   - builds `GmpMenu-v1.1.zip`,
   - creates a draft release `v1.1` titled "GMP Menu v1.1", with the archive and `GmpMenu.json` attached and the milestone's closed issues as release notes. `GmpMenu.json` gives the version and the minimum Godot version (`minGodotVersion` in `config/plugin.properties`); installed menus read it from the latest release to offer updates.
3. Review the draft on GitHub, edit the notes if needed, and publish it.

To release without closing a milestone, run the workflow manually from the Actions tab and enter the version. To create the draft from your machine with the GitHub CLI (`gh`):

```bash
./script/release.sh -n          # dry run: build and show the release notes
./script/release.sh -e 1.1      # check the version, then create the draft release
```

Plugins built from [godot-plugin-template](https://github.com/godot-mobile-plugins/godot-plugin-template) bundle the release set by `gmpMenuVersion` in their `common/config/build.properties`. After publishing, update `gmpMenuVersion` there to ship the new menu.
