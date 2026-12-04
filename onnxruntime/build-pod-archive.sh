#!/usr/bin/env bash
# Rebuilds ONNX Runtime's CocoaPods archive from Microsoft's signed NuGet package, byte for byte the same on every run.
# Usage: bash onnxruntime/build-pod-archive.sh <version> [output directory, default: dist]
set -euo pipefail
export TZ=UTC

version="${1:?usage: build-pod-archive.sh <version> [output directory]}"
out_dir="${2:-dist}"
package="microsoft.ml.onnxruntime"

for tool in curl python3 shasum xxd base64 unzip zip dotnet; do
  command -v "$tool" >/dev/null || { echo "missing tool: $tool" >&2; exit 1; }
done

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
nupkg="$work/$package.$version.nupkg"

curl -fsSL -o "$nupkg" "https://api.nuget.org/v3-flatcontainer/$package/$version/$package.$version.nupkg"

catalog_url="$(curl -fsS --compressed "https://api.nuget.org/v3/registration5-gz-semver2/$package/$version.json" |
  python3 -c 'import json, sys; print(json.load(sys.stdin)["catalogEntry"])')"
published_sha512="$(curl -fsS --compressed "$catalog_url" |
  python3 -c 'import json, sys; d = json.load(sys.stdin); assert d["packageHashAlgorithm"] == "SHA512"; print(d["packageHash"])')"
actual_sha512="$(shasum -a 512 "$nupkg" | cut -d' ' -f1 | xxd -r -p | base64 | tr -d '\n')"
if [ "$published_sha512" != "$actual_sha512" ]; then
  echo "the package does not match the SHA-512 nuget.org publishes for it" >&2
  exit 1
fi

if ! dotnet nuget verify --all "$nupkg" >"$work/verify.log" 2>&1; then
  cat "$work/verify.log" >&2
  exit 1
fi
if ! grep -A1 "Signature type: Author" "$work/verify.log" | grep -q "Subject Name: CN=Microsoft Corporation,"; then
  echo "the package is not signed by Microsoft Corporation" >&2
  exit 1
fi

stage="$work/stage"
mkdir -p "$work/package" "$stage/Headers"
unzip -q "$nupkg" "runtimes/ios/native/onnxruntime.xcframework.zip" "LICENSE" -d "$work/package"
unzip -q "$work/package/runtimes/ios/native/onnxruntime.xcframework.zip" -d "$stage"
cp "$work/package/LICENSE" "$stage/LICENSE"
cp "$stage/onnxruntime.xcframework/ios-arm64/onnxruntime.framework/Headers/"*.h "$stage/Headers/"

find "$stage" -type d -exec chmod 755 {} +
find "$stage" -type f -exec chmod 644 {} +
find "$stage" -exec touch -h -t 202601010000 {} +
mkdir -p "$out_dir"
archive="$(cd "$out_dir" && pwd)/pod-archive-onnxruntime-c-$version.zip"
rm -f "$archive"
(cd "$stage" && find . -mindepth 1 | sed 's|^\./||' | LC_ALL=C sort | zip -q -X -y "$archive" -@)

echo "$(shasum -a 256 "$archive" | cut -d' ' -f1)  $archive"
