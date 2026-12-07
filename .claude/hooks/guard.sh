#!/usr/bin/env bash
# PreToolUse guard for Bash. Exit 2 blocks the call; stderr is shown to Claude.
# Enforces the hard rules in CLAUDE.md that must hold even in auto mode:
# ProPresenter's files and API are off-limits, main changes only through a PR,
# ignored copyright files are never force-added, and pushes carry no forbidden files.

input=$(cat)
cmd=$(printf '%s' "$input" | /usr/bin/python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("command",""))' 2>/dev/null)
[ -z "$cmd" ] && exit 0

block() { echo "BLOCKED by .claude/hooks/guard.sh: $1" >&2; exit 2; }

# Self-test sentinel: proves the hook is wired in.
case "$cmd" in *GUARD_SELFTEST*) block "self-test sentinel" ;; esac

# 1. ProPresenter's folders: read-only commands, or cp/ditto out of them, and nothing else.
pp='(Documents/ProPresenter|Application.{0,2}Support/RenewedVision|Preferences/com\.renewedvision)'
first=$(printf '%s' "$cmd" | awk '{print $1}')
mentions_only=0
case "$cmd" in grep\ *|rg\ *|git\ commit*|git\ log*|git\ diff*|git\ show*) mentions_only=1 ;; esac
if [ "$mentions_only" = 0 ] && printf '%s' "$cmd" | grep -Eiq "$pp"; then
  printf '%s' "$cmd" | grep -Eiq 'Preferences/com\.renewedvision' \
    && block "ProPresenter preference files hold passwords; never read or copy them"
  printf '%s' "$cmd" | grep -Eq '(;|&&|\|\||\||>|`|\$\()' \
    && block "compound command touching ProPresenter's folders; run one plain read or copy command"
  case "$first" in
    ls|find|stat|file|cat|head|tail|shasum|plutil|unzip|zipinfo|sqlite3|xxd|wc) ;;
    cp|ditto)
      last=$(printf '%s' "$cmd" | /usr/bin/python3 -c 'import shlex,sys; print(shlex.split(sys.stdin.read())[-1])' 2>/dev/null)
      printf '%s' "$last" | grep -Eiq "$pp" && block "copy destination is inside ProPresenter's folders"
      ;;
    *) block "only read or copy-out commands may touch ProPresenter's folders (got: $first)" ;;
  esac
  case "$first" in
    unzip) printf '%s' "$cmd" | grep -Eq ' -(l|p|v)\b| -d ' || block "unzip only with -l/-p, or -d to a folder outside ProPresenter's" ;;
    sqlite3) printf '%s' "$cmd" | grep -Eq -- '-readonly' || block "sqlite3 on ProPresenter files only with -readonly" ;;
  esac
fi

# 2. Never control ProPresenter: no app launching or scripting, no calls to its network API.
printf '%s' "$cmd" | grep -Eiq '(osascript|open -a|open -b).*propresenter' && block "never control ProPresenter"
printf '%s' "$cmd" | grep -Eiq '\b(curl|wget|nc|ncat|http|https|websocat)\b.*(localhost|127\.0\.0\.|0\.0\.0\.0|\[::1\]|\.local\b|192\.168\.|\b10\.[0-9]+\.)' \
  && block "no calls to local-network services (ProPresenter's API is off-limits)"

# 3. Git: main only through a PR; never force-add ignored files.
# Only real git invocations count (segments that start with `git`), not text inside heredocs or messages.
gitsegs=$(printf '%s' "$cmd" | /usr/bin/python3 -c '
import re,sys
for s in re.split(r"\n|&&|\|\||;|\|", sys.stdin.read()):
    s=s.strip()
    if re.match(r"git(\s+-C\s+\S+)?\s", s): print(s)')
pushseg=$(printf '%s\n' "$gitsegs" | grep -E '^git(\s+-C\s+\S+)?\s+push\b')
if [ -n "$pushseg" ]; then
  printf '%s' "$pushseg" | grep -Eq '(--force|--force-with-lease|\s-f\b|\s\+)' && block "no force-push"
  printf '%s' "$pushseg" | /usr/bin/python3 -c '
import shlex,sys
t=shlex.split(sys.stdin.read())
sys.exit(1 if any(x in ("main","HEAD:main","refs/heads/main") or x.endswith(":main") for x in t) else 0)' \
    || block "no direct push to main; merge through a pull request (gh pr merge)"
  # Pre-push content check on what the branch adds compared with origin/main,
  # in the repo the push runs in (`cd X && git push` or `git -C X push`).
  dir=$(printf '%s' "$cmd" | /usr/bin/python3 -c '
import re,sys
c=sys.stdin.read()
m=re.search(r"git\s+-C\s+(\S+)",c) or re.search(r"(?:^|&&|;)\s*cd\s+(\S+)",c)
print(m.group(1).strip("\"\x27") if m else ".")')
  cd "$dir" 2>/dev/null || cd .
  files=$(git diff --name-only --diff-filter=AM origin/main...HEAD 2>/dev/null)
  bad=$(printf '%s\n' "$files" | grep -Eia '\.(pro|probundle|mov|mp4|rvbible|plist)$|^resources/' )
  [ -n "$bad" ] && block "push would publish forbidden files: $(echo $bad | tr '\n' ' ')"
  if [ -n "$files" ]; then
    hit=$(git diff origin/main...HEAD 2>/dev/null | grep -Eia '^\+.*(21st Century King James|Deuel Enterprises|Biblica, Inc)' | head -3)
    [ -n "$hit" ] && block "push diff mentions copyrighted Bible text markers; check it: $hit"
  fi
fi
printf '%s\n' "$gitsegs" | grep -Eq '^git(\s+-C\s+\S+)?\s+add\b.*(\s-f\b|--force)' && block "never force-add ignored files"

exit 0
