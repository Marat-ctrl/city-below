#!/bin/zsh
# Run the main project from Finder, even when another Godot project is open.
set -eu
cd "${0:A:h}"
for engine in /Applications/Godot.app/Contents/MacOS/Godot "$HOME/Applications/Godot.app/Contents/MacOS/Godot" "$HOME/Downloads/Godot.app/Contents/MacOS/Godot" "${commands[godot]:-}"; do
    if [[ -x "$engine" && -f "$engine" ]]; then
        cached=(.godot/imported/r62a.glb-*.scn(N))
        if [[ ! -f .godot/uid_cache.bin || ${#cached} == 0 || assets/trains/r62a.glb -nt "${cached[1]:-}" ]]; then
            "$engine" --headless --path "$PWD" --import
        fi
        exec "$engine" --path "$PWD" "$@"
    fi
done
echo "Для запуска установите Godot 4.7.2 и откройте project.godot в папке City Below."
exit 1
