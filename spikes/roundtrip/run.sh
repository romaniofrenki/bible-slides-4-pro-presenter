#!/bin/bash
# Spike S3: round-trips the user's real files through the generated Swift types.
# Reads the originals in place (read only) and writes every output under <main checkout>/local/scratch/s3/.
# Never point OUT at a ProPresenter folder.
set -euo pipefail

SPIKE="$(cd "$(dirname "$0")" && pwd)"
# The main checkout, also when this runs from a git worktree.
MAIN="$(cd "$(git -C "$SPIKE" rev-parse --git-common-dir)/.." && pwd)"
OUT="$MAIN/local/scratch/s3"
PROTO="$SPIKE/../proto"
WRAPPER="$SPIKE/../pro-generator"   # all.proto: imports presentation and template for protoc --decode
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

FILES=(
  "presentation|$HOME/Documents/ProPresenter/Libraries/Другое/Test.pro"
  "theme|$HOME/Documents/ProPresenter/Themes/Basic theme/Theme"
)
for f in "$MAIN"/resources/*.pro; do FILES+=("presentation|$f"); done

mkdir -p "$OUT"
swift build -c release --package-path "$SPIKE" >/dev/null
BIN="$(swift build -c release --package-path "$SPIKE" --show-bin-path)/roundtrip"

n=0
for entry in "${FILES[@]}"; do
  kind="${entry%%|*}"; in="${entry#*|}"
  n=$((n + 1)); out="$OUT/$n.out"
  echo "== $(basename "$in") ($kind)"
  "$BIN" "$kind" "$in" "$out"
  if cmp -s "$in" "$out"; then
    echo "   byte-identical"
  else
    echo "   DIFFERENT; first differing bytes:"; cmp -l "$in" "$out" | head -5 || true
    type="rv.data.Presentation"; [ "$kind" = theme ] && type="rv.data.Template.Document"
    protoc -I "$PROTO" -I "$WRAPPER" --decode "$type" all.proto < "$in" > "$OUT/$n.in.txt"
    protoc -I "$PROTO" -I "$WRAPPER" --decode "$type" all.proto < "$out" > "$OUT/$n.out.txt"
    if diff -q "$OUT/$n.in.txt" "$OUT/$n.out.txt" >/dev/null; then
      echo "   decoded text identical"
    else
      echo "   decoded text differs: diff $OUT/$n.in.txt $OUT/$n.out.txt"
    fi
  fi
done
