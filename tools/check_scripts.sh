#!/bin/sh
# Loads every script once so that mistakes show up quickly
cd "$(dirname "$0")/../game" && for f in scripts/*.gd; do ${GODOT:-godot} --headless --check-only -s res://$f 2>&1 | grep -E "SCRIPT ERROR|Parse Error|at: GDScript" | grep -v "Compile Error: Failed to compile depended" ; done
