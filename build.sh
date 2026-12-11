#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEV_PLUGINS_DIR="/c/ProgramData/Jagex/RuneScape-BETA/dev_plugins"

build_plugin() {
    local source_dir="$1"
    local plugin_dir="$2"
    local modules_source="${3:-$source_dir/modules}"
    local resources_source="${4:-$source_dir/resources}"
    local build_dir="$DEV_PLUGINS_DIR/$plugin_dir"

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

    echo "build complete: $build_dir"
}

build_plugin "$ROOT" "ConfigManager Library"
build_plugin "$ROOT/examples/basic_usage" "ConfigManager Example" "$ROOT/modules" "$ROOT/resources"
