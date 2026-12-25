#!/bin/bash
# Films shots of the teaser into $FILM: FILM=<folder> game/source/teaser/film.sh push catch ... (all without arguments)
set -euo pipefail
cd "$(dirname "$0")/../../.."
export G=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot} F=${FILM:?a folder for the frames, about 12 GB}
[ $# -gt 0 ] || set -- calm grid push catch launch table bang bowling quake pond frost embers boss title
# A recording is as big as the window of the project, whatever --resolution says.
[ -e override.cfg ] && { echo "override.cfg is in the way"; exit 1; }
trap 'rm -f override.cfg' EXIT
printf '[display]\nwindow/size/window_width_override=1920\nwindow/size/window_height_override=1080\n' > override.cfg
film() {
	mkdir -p "$F/$1"
	SHOT=$1 "$G" --path . --disable-vsync --fixed-fps 60 --write-movie "$F/$1/f.png" -s res://game/source/teaser/shots.gd > "$F/$1/log.txt" 2>&1
	grep -hE 'REFUSED|SCRIPT ERROR|Parse' "$F/$1/log.txt" || true
	echo "$1: $(ls "$F/$1" | grep -c png) frames, $(grep MARK "$F/$1/log.txt")"
}
export -f film
printf '%s\n' "$@" | xargs -P 3 -I{} bash -c 'film {}'
