#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEV_PLUGINS_DIR="/c/ProgramData/Jagex/RuneScape-BETA/dev_plugins"

build_plugin() {
    local source_dir="$1"
    local plugin_dir="$2"
    local modules_source="${3:-$source_dir/modules}"
    local resources_source="${4:-$source_dir/resources}"
    local expected_name="$5"
    local expected_settings_icon="$6"
    local build_dir="$DEV_PLUGINS_DIR/$plugin_dir"

    if ! grep -Eq '"name"[[:space:]]*:[[:space:]]*"'"$expected_name"'"' "$source_dir/plugin.json"; then
        echo "error: $source_dir/plugin.json does not declare '$expected_name'" >&2
        return 1
    fi
    if ! grep -Eq '"hasSettingsIcon"[[:space:]]*:[[:space:]]*'"$expected_settings_icon" "$source_dir/plugin.json"; then
        echo "error: $source_dir/plugin.json must set hasSettingsIcon to $expected_settings_icon" >&2
        return 1
    fi
    if [[ ! -f "$source_dir/main.lua" ]]; then
        echo "error: missing entry point $source_dir/main.lua" >&2
        return 1
    fi

    mkdir -p "$build_dir"
    cp "$source_dir/main.lua" "$build_dir/main.lua"
    cp "$source_dir/plugin.json" "$build_dir/plugin.json"
    if [[ -d "$modules_source" ]]; then
        mkdir -p "$build_dir/modules"
        cp -R "$modules_source/." "$build_dir/modules/"
    fi
    if [[ -d "$resources_source" ]]; then
        mkdir -p "$build_dir/resources"
        cp -R "$resources_source/." "$build_dir/resources/"
    fi

    cmp -s "$source_dir/plugin.json" "$build_dir/plugin.json"
    cmp -s "$source_dir/main.lua" "$build_dir/main.lua"

    echo "build complete: $build_dir"
}

build_plugin "$ROOT" "ConfigManager Library" "$ROOT/modules" "$ROOT/resources" "ConfigManager Library" false
build_plugin "$ROOT/examples/basic_usage" "ConfigManager Example" "$ROOT/modules" "$ROOT/resources" "ConfigManager Example" true
