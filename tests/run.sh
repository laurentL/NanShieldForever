#!/bin/sh
# Vérifie NanShield Forever sans client de jeu : syntaxe Lua 5.1 et simulation de l'API Forever.
set -e
cd "$(dirname "$0")/.."
LUAC=$(command -v luac5.1 || command -v luac)
LUA=$(command -v lua5.1 || command -v lua)
FILES="Locales.lua NanShieldForever.lua Options.lua"
"$LUAC" -p $FILES tests/mock.lua tests/check_locales.lua
echo "syntaxe OK"
"$LUA" tests/check_locales.lua Locales.lua
for mode in settings nosettings; do
    "$LUA" tests/mock.lua "$mode" $FILES
done
