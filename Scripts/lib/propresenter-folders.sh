# Sourced by the scripts that write files (bash): the check that keeps them out of ProPresenter's
# folders (PL-2), as OutputLocation checks it. Sourced by make-app.sh, check-app.sh and
# make-user-folders.sh: the one copy of this check.
#
#   refuse_protected <dir>   exits 2 with a message when <dir> is inside one of ProPresenter's
#                            folders; returns otherwise. Run it before anything is created.

# An absolute path with symbolic links resolved as far as it exists, `.` and `..` applied to the
# rest, and a /System/Volumes/Data prefix taken off (the data volume's folders are reachable
# both ways).
resolve() {
  local path="$1" rest="" part result=""
  case "$path" in /*) ;; *) path="$PWD/$path" ;; esac
  while [ ! -d "$path" ]; do
    rest="/$(basename "$path")$rest"
    path="$(dirname "$path")"
  done
  path="$(cd "$path" && pwd -P)$rest"
  local IFS=/
  set -f
  for part in $path; do
    case "$part" in
      "" | .) ;;
      ..) result="${result%/*}" ;;
      *) result="$result/$part" ;;
    esac
  done
  set +f
  shopt -s nocasematch
  case "$result" in /System/Volumes/Data/*) result="${result#/System/Volumes/Data}" ;; esac
  shopt -u nocasematch
  echo "${result:-/}"
}

# Never into ProPresenter's folders, by path (case ignored, as the Mac's file system does) and by
# identity (device and inode) of every existing folder on the way up, as OutputLocation checks it.
refuse_protected() {
  local out protected folder ancestor
  out="$(resolve "$1")"
  for protected in "$HOME/Documents/ProPresenter" "$HOME/Library/Application Support/RenewedVision" \
                   "/Library/Application Support/RenewedVision"; do
    folder="$(resolve "$protected")"
    shopt -s nocasematch
    case "$out/" in "$folder/"* | "$protected/"*)
      echo "error: refused: $1 is inside ProPresenter's folder $protected (PL-2)" >&2
      exit 2 ;;
    esac
    shopt -u nocasematch
    [ -d "$protected" ] || continue
    ancestor="$out"
    while :; do
      if [ -e "$ancestor" ] && [ "$(stat -f '%d:%i' "$ancestor")" = "$(stat -f '%d:%i' "$protected")" ]; then
        echo "error: refused: $1 is inside ProPresenter's folder $protected (PL-2)" >&2
        exit 2
      fi
      [ "$ancestor" = "/" ] && break
      ancestor="$(dirname "$ancestor")"
    done
  done
}
