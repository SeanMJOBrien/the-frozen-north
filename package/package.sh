#!/bin/bash
# Build a turn-key server bundle: dist/tfn-server-<version>.zip
# Run from anywhere; works on Linux and macOS (Apple silicon). Needs `zip`.
# Usage: package/package.sh [--skip-build]   (--skip-build reuses .build/modules/TFN.mod)
set -e
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

case "$(uname -s)-$(uname -m)" in
    Linux-*)       TOOLS=linux ;;
    Darwin-arm64)  TOOLS=macos_arm64 ;;
    *) echo "Unsupported build platform $(uname -s)-$(uname -m)"; exit 1 ;;
esac

hash="$(git rev-parse HEAD | cut -c1-6)"
stamp="$(git log -1 --format=%cd --date=format:'%d %b %y')"
version="$(git log -1 --format=%cd --date=format:'%Y%m%d')-$hash"
name="tfn-server-$version"
stage="$REPO/dist/$name"

if [ "$1" != "--skip-build" ]; then
    rm -rf .build/modules .build/override
    mkdir -p .build
    cp -r override/. .build/override/
    desc="$(cat mod_desc.txt)
Last Updated: $stamp ($hash)"
    "$PWD/tools/$TOOLS/nasher/nasher" install --clean \
        --erfUtil:"$PWD/tools/$TOOLS/neverwinter/nwn_erf" \
        --gffUtil:"$PWD/tools/$TOOLS/neverwinter/nwn_gff" \
        --tlkUtil:"$PWD/tools/$TOOLS/neverwinter/nwn_tlk" \
        --nssCompiler:"$PWD/tools/$TOOLS/nwnsc/nwnsc" \
        --installDir:"$PWD/.build" --nssFlags:"-oe -i $PWD/nwn-base-scripts" \
        --no --modDescription="$desc"
fi
[ -f .build/modules/TFN.mod ] || { echo "TFN.mod was not built, aborting."; exit 1; }

rm -rf "$stage"
mkdir -p "$stage/modules" "$stage/override" "$stage/config" "$stage/database" "$stage/logs"
cp .build/modules/TFN.mod "$stage/modules/"
cp -r override/. "$stage/override/"
cp config/common.env "$stage/config/"
cp LICENSE.md "$stage/"
cp package/bundle/{docker-compose.yml,setup.sh,start.sh,stop.sh,setup.ps1,start.bat,stop.bat,README.txt} "$stage/"
chmod +x "$stage"/*.sh
# Windows scripts want CRLF line endings.
for f in start.bat stop.bat setup.ps1 README.txt; do sed -i.bak 's/\r$//; s/$/\r/' "$stage/$f"; rm -f "$stage/$f.bak"; done

# Prebuilt, ready-to-use databases built from the seeded_database dumps.
for db in treasures tmapsolutions randspellbooks prettify spawns areadistances; do
    "$PWD/tools/$TOOLS/sqlite/sqlite3" "$stage/database/$db.sqlite3" < "seeded_database/$db.txt"
done

echo "Source code for this build (AGPL): https://github.com/The-Frozen-North/tfn-module  (commit $(git rev-parse HEAD))" > "$stage/SOURCE.txt"

(cd dist && rm -f "$name.zip" && zip -qr "$name.zip" "$name")
echo "Built dist/$name.zip ($(du -h "dist/$name.zip" | cut -f1))"
