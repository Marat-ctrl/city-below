#!/bin/zsh
set -eu
exec "${0:A:h}/Играть.command" res://scenes/city_preview.tscn "$@"
