import json, subprocess, sys
# Run: python3 .claude/hooks/guard_test.py "$PWD"   (expects 0 failures)

repo = sys.argv[1]
cases = [
    (2, 'echo GUARD_' + 'SELFTEST'),
    (0, 'ls ~/Documents/ProPresenter/Libraries'),
    (0, 'cp ~/Library/Application\\ Support/RenewedVision/ProPresenter/Bibles/x.rvbible /tmp/s/'),
    (2, 'cp /tmp/x.pro ~/Documents/ProPresenter/Libraries/'),
    (2, 'rm -rf ~/Documents/ProPresenter/x'),
    (2, 'cat ~/Documents/ProPresenter/a > /tmp/b'),
    (2, 'plutil -p ~/Library/Preferences/com.renewedvision.ProPresenter7.plist'),
    (2, 'sqlite3 ~/Library/Application\\ Support/RenewedVision/x.db .tables'),
    (0, 'sqlite3 -readonly ~/Library/Application\\ Support/RenewedVision/x.db .tables'),
    (0, 'grep -rn "Documents/ProPresenter" docs'),
    (0, 'git commit -m "never write to ~/Documents/ProPresenter"'),
    (2, 'curl http://localhost:1025/v1/presentation'),
    (0, 'curl -s https://api.github.com/repos/x'),
    (2, 'osascript -e "tell application \\"ProPresenter\\" to activate"'),
    (2, 'open -a ProPresenter x.pro'),
    (2, 'git push origin main'),
    (2, 'cd .worktrees/E01-T01 && git push origin HEAD:main'),
    (0, 'git push -u origin ticket/E01-T01'),
    (0, 'cd .worktrees/E01-T01 && git push -u origin ticket/E01-T01-x'),
    (2, 'git push --force origin ticket/x'),
    (2, 'git add -f resources/x.pro'),
    (0, 'git add docs/tickets'),
    (0, "cat > x.md <<'EOF'\nnever git add -f and never git push origin main\nEOF"),
    (0, 'swift test'),
    (0, 'gh pr merge 3 --squash --delete-branch'),
]
fail = 0
for exp, c in cases:
    r = subprocess.run([repo + '/.claude/hooks/guard.sh'], input=json.dumps({"tool_input": {"command": c}}),
                       capture_output=True, text=True, cwd=repo)
    ok = r.returncode == exp
    fail += not ok
    print('ok  ' if ok else 'FAIL', r.returncode, repr(c)[:72], r.stderr.strip()[30:100])
print('failures:', fail)
