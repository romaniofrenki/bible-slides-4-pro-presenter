#!/usr/bin/python3 -I
"""Tests for guard.py. Run: python3 .claude/hooks/guard_test.py  (expects 0 failures)."""
import json
import os
import subprocess
import sys

HOOK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "guard.py")
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PPD = "~/Documents/ProPresenter"
RV = "~/Library/Application\\ Support/RenewedVision"
SYS_RV = '"/Library/Application Support/RenewedVision/RVBibles/v2"'

BLOCK, ALLOW = 2, 0
cases = [
    (BLOCK, "echo GUARD_" + "SELFTEST"),
    # Reading ProPresenter's folders: fine, in any form.
    (ALLOW, f"ls {PPD}/Libraries"),
    (ALLOW, f"ls -R {PPD}/Themes | head -50"),
    (ALLOW, f"cp {RV}/ProPresenter/x.rvbible local/scratch/"),
    (ALLOW, f"mkdir -p local/scratch && cp '{PPD}/Themes/Basic theme/Theme' local/scratch/"),
    (ALLOW, f"ls {SYS_RV}"),
    (ALLOW, f"cat {PPD}/a > local/scratch/b"),
    (ALLOW, f"sqlite3 -readonly {RV}/x.db .tables"),
    (ALLOW, f"plutil -p {PPD}/x.plist"),
    (ALLOW, f"unzip -l {RV}/b.rvbible"),
    (ALLOW, f"unzip -o {RV}/b.rvbible -d local/scratch/b"),
    (ALLOW, f"find {PPD} -name '*.pro'"),
    (ALLOW, 'grep -rn "Documents/ProPresenter" docs'),
    (ALLOW, 'git commit -m "never write to ~/Documents/ProPresenter"'),
    (ALLOW, 'cd .worktrees/X && git commit -m "PL-2: reject ~/Documents/ProPresenter"'),
    (ALLOW, 'git -C .worktrees/X commit -m "reject ~/Documents/ProPresenter"'),
    (ALLOW, 'gh pr create --title t --body "never writes into ~/Documents/ProPresenter"'),
    (ALLOW, "git commit -m \"$(cat <<'EOF'\nPL-2: never write ~/Documents/ProPresenter\nEOF\n)\""),
    # Writing into them: blocked.
    (BLOCK, f"cp /tmp/x.pro {PPD}/Libraries/"),
    (BLOCK, f"rm -rf {PPD}/x"),
    (BLOCK, f"mv local/a {SYS_RV}/a"),
    (BLOCK, f'echo hi > "{PPD}/x"'),
    (BLOCK, f"find {PPD} -name '*.tmp' -delete"),
    (BLOCK, f"unzip -o x.zip -d {PPD}/Themes"),
    (BLOCK, f"plutil -convert xml1 {PPD}/x.plist"),
    (BLOCK, f"sqlite3 {RV}/x.db .tables"),
    (BLOCK, f"sed -i '' s/a/b/ {PPD}/x"),
    (BLOCK, f"cd {PPD} && ls"),
    (BLOCK, "plutil -p ~/Library/Preferences/com.renewedvision.ProPresenter7.plist"),
    # Never control ProPresenter.
    (BLOCK, "curl http://localhost:1025/v1/presentation"),
    (BLOCK, "curl -s 192.168.1.20:50001/version"),
    (ALLOW, "curl -s https://api.github.com/repos/x"),
    (ALLOW, 'gh pr create --body "see https://example.com, needs macOS 10.15 or later, host.local is fine"'),
    (BLOCK, 'osascript -e "tell application \\"ProPresenter\\" to activate"'),
    (BLOCK, "open -a ProPresenter x.pro"),
    (BLOCK, "open local/out/for-user/test.pro"),
    # Git.
    (BLOCK, "git push origin main"),
    (BLOCK, "cd .worktrees/E01-T01 && git push origin HEAD:main"),
    (BLOCK, "git push --force origin ticket/x"),
    (BLOCK, "git push origin +ticket/x"),
    (BLOCK, "git push --all origin"),
    (BLOCK, "git add -f resources/x.pro"),
    (ALLOW, "git add docs/tickets"),
    (ALLOW, "git push -u origin setup/one-shot-run"),
    (ALLOW, "cat > x.md <<'EOF'\nnever git add -f and never git push origin main\nEOF"),
    (ALLOW, "DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test 2>&1 | tail -20"),
    (ALLOW, "gh pr merge 3 --squash --delete-branch"),
    (ALLOW, "podman run --rm --network none --read-only -v $PWD/local/q:/in:ro python:3.13-slim python /in/x.py"),
]

fail = 0
for expected, cmd in cases:
    r = subprocess.run([HOOK], input=json.dumps({"tool_input": {"command": cmd}}),
                       capture_output=True, text=True, cwd=REPO)
    ok = r.returncode == expected
    fail += not ok
    if not ok or "-v" in sys.argv:
        print("ok  " if ok else "FAIL", r.returncode, repr(cmd)[:90], r.stderr.strip()[30:120])
print(f"{len(cases)} cases, {fail} failures")
sys.exit(1 if fail else 0)
