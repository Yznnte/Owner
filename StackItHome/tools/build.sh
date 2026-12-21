#!/bin/bash
# needs rojo and lune in the PATH
set -e
cd "$(dirname "$0")/.."
mkdir -p build
rojo build default.project.json -o build/code.rbxl
lune run tools/build.luau
rm build/code.rbxl
