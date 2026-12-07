#!/bin/bash
# Generates Sources/ProPresenterSchema/*.pb.swift from the .proto files in spikes/proto.
#
# Source of the .proto files: greyshirtguy/ProPresenter7-Proto, autogen-proto/ (MIT, see
# spikes/proto/LICENSE). The ProPresenter version they describe is in spikes/proto/version.txt.
#
# Only the transitive import closure of presentation.proto and template.proto is generated.
# google/protobuf/* imports are skipped: the SwiftProtobuf runtime ships those types.
#
# Needs: protoc (Homebrew) and protoc-gen-swift 1.42.1 (the same version as the
# swift-protobuf pin in Package.swift). Rerunnable; deletes the old output first.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROTO_DIR="$ROOT/spikes/proto"
OUT_DIR="$ROOT/Sources/ProPresenterSchema"
ROOTS=(presentation.proto template.proto)
EXPECTED_PLUGIN="protoc-gen-swift 1.42.1"

echo "protoc:           $(protoc --version)"
plugin_version="$(protoc-gen-swift --version)"
echo "protoc-gen-swift: $plugin_version"
if [ "$plugin_version" != "$EXPECTED_PLUGIN" ]; then
  echo "error: expected $EXPECTED_PLUGIN to match the swift-protobuf pin" >&2
  exit 1
fi
echo "schema:           $(cat "$PROTO_DIR/version.txt")"

# Walk the imports breadth-first; the queue doubles as the visited list.
queue=("${ROOTS[@]}")
i=0
while [ "$i" -lt "${#queue[@]}" ]; do
  file="${queue[$i]}"
  i=$((i + 1))
  while IFS= read -r dep; do
    case "$dep" in google/protobuf/*) continue ;; esac
    case " ${queue[*]} " in *" $dep "*) ;; *) queue+=("$dep") ;; esac
  done < <(sed -n 's/^import "\(.*\)";.*/\1/p' "$PROTO_DIR/$file")
done

closure=()
while IFS= read -r f; do closure+=("$f"); done < <(printf '%s\n' "${queue[@]}" | LC_ALL=C sort)

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"
(cd "$PROTO_DIR" && protoc -I . \
  --swift_out="$OUT_DIR" \
  --swift_opt=Visibility=Public \
  "${closure[@]}")

echo "generated ${#closure[@]} files into ${OUT_DIR#"$ROOT"/}"
