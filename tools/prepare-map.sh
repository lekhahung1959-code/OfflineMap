#!/bin/bash
set -euo pipefail

ROOT="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
MAP_DIR="$ROOT/App/Resources/Map"
MAP_FILE="$MAP_DIR/data-vietnam-z15.pmtiles"
REGION_FILE="$ROOT/App/Resources/geo/vietnam.geojson"
EXPECTED_MAP_SHA="8fc8f685fa199edd5ae31d37c2c4ac954f40d82fec786b1d89ff28140f6be2f2"
EXPECTED_MAP_SIZE="503793055"
PMTILES_VERSION="1.31.2"

if [ "$(uname -s)" != "Darwin" ]; then
  echo "prepare-map.sh must run on macOS (Darwin)." >&2
  exit 1
fi
test -f "$REGION_FILE"
mkdir -p "$MAP_DIR"

if [ -f "$MAP_FILE" ]; then
  test "$(stat -f%z "$MAP_FILE")" = "$EXPECTED_MAP_SIZE"
  echo "$EXPECTED_MAP_SHA  $MAP_FILE" | shasum -a 256 -c -
  exit 0
fi

rm -f "$MAP_FILE"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

case "$(uname -m)" in
  arm64)
    ARCH="Darwin_arm64"
    ZIP_SHA="40528f7f616fcbf91207cd48c8fc023d213f6d86c0cbf1f748732803d1880f3d"
    ;;
  x86_64)
    ARCH="Darwin_x86_64"
    ZIP_SHA="1f0dc02eee6c58312dd6c509faee1b5c32f0596568af1bf51f1b034e7a88a65b"
    ;;
  *)
    echo "Unsupported macOS architecture: $(uname -m)" >&2
    exit 1
    ;;
esac

ZIP_URL="https://github.com/protomaps/go-pmtiles/releases/download/v${PMTILES_VERSION}/go-pmtiles-${PMTILES_VERSION}_${ARCH}.zip"
ZIP_FILE="$TMP_DIR/go-pmtiles.zip"

echo "Downloading go-pmtiles ${PMTILES_VERSION} for ${ARCH}..."
curl -fL --retry 3 --connect-timeout 30 -o "$ZIP_FILE" "$ZIP_URL"
echo "$ZIP_SHA  $ZIP_FILE" | shasum -a 256 -c -

mkdir -p "$TMP_DIR/bin"
unzip -q "$ZIP_FILE" -d "$TMP_DIR/bin"
PMTILES_BIN=""
while IFS= read -r candidate; do
  PMTILES_BIN="$candidate"
  break
done < <(find "$TMP_DIR/bin" -type f \( -name pmtiles -o -name go-pmtiles \))
if [ -z "$PMTILES_BIN" ]; then
  echo "go-pmtiles binary not found in release archive" >&2
  exit 1
fi
chmod +x "$PMTILES_BIN"

echo "Extracting Vietnam polygon at maxzoom 15..."
"$PMTILES_BIN" extract \
  https://build.protomaps.com/20261203.pmtiles \
  "$MAP_FILE" \
  --region="$REGION_FILE" \
  --maxzoom=15

ACTUAL_SIZE="$(stat -f%z "$MAP_FILE")"
if [ "$ACTUAL_SIZE" != "$EXPECTED_MAP_SIZE" ]; then
  echo "Unexpected map size: $ACTUAL_SIZE (expected $EXPECTED_MAP_SIZE)" >&2
  exit 1
fi

echo "$EXPECTED_MAP_SHA  $MAP_FILE" | shasum -a 256 -c -
"$PMTILES_BIN" verify "$MAP_FILE"
echo "Bundled map ready: $MAP_FILE"
