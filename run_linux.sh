#!/usr/bin/env sh
# Runs Soli straight from source. Set GODOT to your Godot 4.7 binary if it
# isn't on PATH as `godot`.
cd "$(dirname "$0")"
exec "${GODOT:-godot}" --path .
