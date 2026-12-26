#!/usr/bin/env bash
# build.sh: builds the patched library of one official runner release from its source and writes a folder that apply.sh and
# the image builds use: Runner.Worker.dll and SHA256SUMS of the official and the new file. The package must be the official
# archive, already checked against its checksum. Needs Docker.
# Usage: build.sh --version 2.339.1 --runtime linux-x64|win-x64 --package ARCHIVE --out DIR
# Exit code 0: built. 3: the patch does not fit this release, so use the stock runner; DIR is empty. Other: the build failed.
set -euo pipefail

SDK=mcr.microsoft.com/dotnet/sdk:8.0.428@sha256:1b955f179b02df4f0eb5fadedaa898cbe44d620a64aab52eec72c8e91d1355b5
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { echo 'usage: build.sh --version VERSION --runtime linux-x64|win-x64 --package ARCHIVE --out DIR' >&2; exit 2; }
VERSION="" RUNTIME="" PACKAGE="" OUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --version) VERSION="${2:-}" ;;
    --runtime) RUNTIME="${2:-}" ;;
    --package) PACKAGE="${2:-}" ;;
    --out) OUT="${2:-}" ;;
    *) usage ;;
  esac
  shift 2 || usage
done
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$RUNTIME" =~ ^(linux|win)-x64$ && -f "$PACKAGE" && -n "$OUT" ]] || usage

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT" "$WORK/package" "$WORK/out"
rm -f "$OUT/Runner.Worker.dll" "$OUT/SHA256SUMS" "$OUT/commit"
files=(bin/Runner.Worker.dll bin/Runner.Sdk.dll)
case "$RUNTIME" in
  win-x64) unzip -q "$PACKAGE" "${files[@]}" -d "$WORK/package" ;;
  *) tar xzf "$PACKAGE" -C "$WORK/package" "${files[@]/#/./}" ;;
esac
chmod 755 "$WORK" "$WORK/package" "$WORK/package/bin"; chmod 777 "$WORK/out"

code=0
docker run --rm --cpus 8 --tmpfs /tmp:exec,mode=1777 --user 1654:1654 -e "RUNNER_VERSION=$VERSION" -e "RUNTIME=$RUNTIME" -e "TEST_FILTER=${TEST_FILTER:-}" \
  -v "$HERE":/patch:ro -v "$WORK/package":/package:ro -v "$WORK/out":/out "$SDK" bash /patch/inside.sh || code=$?
[ "$code" = 0 ] || exit "$code"
{
  echo "$(sha256sum < "$WORK/package/bin/Runner.Worker.dll" | cut -d' ' -f1)  official"
  echo "$(sha256sum < "$WORK/out/Runner.Worker.dll" | cut -d' ' -f1)  patched"
} > "$WORK/SHA256SUMS"
install -m 644 "$WORK/out/Runner.Worker.dll" "$WORK/out/commit" "$WORK/SHA256SUMS" "$OUT"
echo "runner-patch: built Runner.Worker.dll of $VERSION for $RUNTIME"
