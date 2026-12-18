#!/bin/zsh
# Run the main project from Finder, even when another Godot project is open.
set -eu
cd "${0:A:h}"
needs_import() {
    local source
    local -a cached
    [[ -f .godot/uid_cache.bin ]] || return 0
    cached=(.godot/imported/r62a.glb-*.scn(N))
    [[ ${#cached} == 0 || assets/trains/r62a.glb -nt "${cached[1]:-}" ]] && return 0
    for source in assets/stations/*.glb(N); do
        cached=(.godot/imported/${source:t}-*.scn(N))
        [[ ${#cached} == 0 || "$source" -nt "${cached[1]:-}" ]] && return 0
    done
    # A previous build may have cached the train but lack the platform maps.
    for source in materials/*.png(N); do
        cached=(.godot/imported/${source:t}-*.ctex(N))
        [[ ${#cached} == 0 || "$source" -nt "${cached[1]:-}" ]] && return 0
    done
    return 1
}
for engine in /Applications/Godot.app/Contents/MacOS/Godot "$HOME/Applications/Godot.app/Contents/MacOS/Godot" "$HOME/Downloads/Godot.app/Contents/MacOS/Godot" "${commands[godot]:-}"; do
    if [[ -x "$engine" && -f "$engine" ]]; then
        if needs_import; then
            "$engine" --path "$PWD" --import --rendering-method gl_compatibility
        fi
        exec "$engine" --path "$PWD" --windowed --resolution 1920x1080 "$@"
    fi
done
echo "Для запуска установите Godot 4.7.2 и откройте project.godot в папке City Below."
exit 1
