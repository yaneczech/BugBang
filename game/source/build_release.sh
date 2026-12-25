#!/bin/bash
# Makes the games for players: dist/*.zip for Mac and Windows. Needs the export templates of the same Godot.
# Builds the last commit, not the working folder, so nothing half done or stray gets in.
# NOTARY=<profile of notarytool store-credentials> also signs the Mac game with the Developer ID and has Apple notarise it.
set -euo pipefail
cd "$(dirname "$0")/../.."
HERE=$PWD
G=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
N="Bug Bang"
W=$(mktemp -d)
trap 'rm -rf "${W:?}"' EXIT
mkdir -p dist "$W/src" "$W/mac" "$W/windows"
git archive HEAD | tar -x -C "$W/src"
# Already converted textures save minutes; Godot checks them and makes the missing ones.
if [ -d .godot/imported ]; then mkdir "$W/src/.godot"; cp -R .godot/imported "$W/src/.godot/"; fi
cd "$W/src"
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
APP="$W/mac/$N.app"
"$G" --headless --path . --import > "$HERE/dist/import.log" 2>&1
OUT="$W/LICENCE.txt" "$G" --headless --path . -s res://game/source/release_licences.gd > /dev/null
"$G" --headless --path . --export-release macOS "$APP" > "$HERE/dist/mac.log" 2>&1 &
MAC=$!
"$G" --headless --path . --export-release Windows "$W/windows/$N.exe" > "$HERE/dist/windows.log" 2>&1
wait $MAC
if [ -n "${NOTARY:-}" ]; then
	xattr -cr "$APP"
	codesign --force --options runtime --timestamp --sign "Developer ID Application" "$APP"
	codesign --verify --deep --strict "$APP"
	ditto -c -k --keepParent "$APP" "$W/notary.zip"
	xcrun notarytool submit "$W/notary.zip" --keychain-profile "$NOTARY" --wait | tee "$HERE/dist/notary.log"
	grep -q 'status: Accepted' "$HERE/dist/notary.log"
	xcrun stapler staple "$APP"
fi
for one in mac windows; do
	cp game/source/release_readme.txt "$W/$one/CTI ME.txt"
	cp "$W/LICENCE.txt" "$W/$one/"
	cp LICENSE.md "$W/$one/LICENCE HRY.txt"
	rm -f "$HERE/dist/BugBang-$V-$one.zip"
	(cd "$W/$one" && zip -qry -X "$HERE/dist/BugBang-$V-$one.zip" . -x '.DS_Store')
done
cd "$HERE/dist"
shasum -a 256 "BugBang-$V-mac.zip" "BugBang-$V-windows.zip" > "BugBang-$V-SHA256.txt"
grep -hE 'ERROR|WARNING' mac.log windows.log || true
ls -lh "BugBang-$V"*
