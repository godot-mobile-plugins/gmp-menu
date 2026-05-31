#!/bin/bash
#
# © 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#

# Define the target internal directory structure
ARCHIVE_DIR="res/addons/GMPShared/menu"

# Capture the original directory to ensure the zip is saved correctly
ORIG_DIR="$PWD"

# Check if src directory exists
if [ ! -d "src" ]; then
    echo "Error: 'src' directory not found in the current location."
    exit 1
fi

# Check if the properties file exists
if [ ! -f "config/plugin.properties" ]; then
    echo "Error: 'config/plugin.properties' file not found."
    exit 1
fi

# Extract the pluginVersion value (stripping any potential carriage returns)
PLUGIN_VERSION=$(grep '^pluginVersion=' config/plugin.properties | cut -d'=' -f2 | tr -d '\r')

# Define the output ZIP file name
OUTPUT_ZIP="GmpMenu-v${PLUGIN_VERSION}.zip"

if [ -z "$PLUGIN_VERSION" ]; then
    echo "Error: Could not extract pluginVersion from config/plugin.properties."
    exit 1
fi

# Create a temporary staging area
TEMP_STAGE=$(mktemp -d)

# Recreate the target structure inside the temp directory
mkdir -p "$TEMP_STAGE/$ARCHIVE_DIR"

# Copy everything from src into the nested target directory
cp -r src/. "$TEMP_STAGE/$ARCHIVE_DIR/"

# Replace @version@ with the extracted version across all staged files.
# Uses `uname` to handle the difference between macOS (BSD sed) and Ubuntu (GNU sed).
if [ "$(uname)" = "Darwin" ]; then
    # macOS syntax
    find "$TEMP_STAGE/$ARCHIVE_DIR" -type f -exec sed -i '' "s/@version@/${PLUGIN_VERSION}/g" {} +
else
    # Linux / Ubuntu syntax
    find "$TEMP_STAGE/$ARCHIVE_DIR" -type f -exec sed -i "s/@version@/${PLUGIN_VERSION}/g" {} +
fi

# Navigate to temp directory, zip the contents, and save to original directory
(cd "$TEMP_STAGE" && zip -r "$ORIG_DIR/$OUTPUT_ZIP" .)

# Clean up the temporary staging directory
rm -rf "$TEMP_STAGE"

echo "Success: Created $OUTPUT_ZIP containing the src files under $ARCHIVE_DIR (Version: $PLUGIN_VERSION)"
