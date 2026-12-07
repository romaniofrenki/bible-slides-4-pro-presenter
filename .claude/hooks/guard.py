#!/usr/bin/python3 -I
"""PreToolUse guard for Bash. Exit 2 blocks the call; stderr is shown to Claude.

Enforces the hard rules in CLAUDE.md that must hold in every permission mode:
ProPresenter's files and API are off-limits, `main` changes only through a PR,
ignored files are never force-added, and pushes carry no forbidden files.
Tested by guard_test.py.
"""
import json
import os
import re
import shlex
import subprocess
import sys

PP = re.compile(r"(Documents/ProPresenter|Application.{0,2}Support/RenewedVision)", re.I)
PREFS = re.compile(r"Preferences/com\.renewedvision", re.I)
LOCAL_HOST = re.compile(
    r"^(localhost|127\.|0\.0\.0\.0|\[?::1\]?|.*\.local|192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.)", re.I)
NET_TOOLS = {"curl", "wget", "nc", "ncat", "netcat", "websocat", "http", "https", "xh", "telnet"}
WRITE_CMDS = {"rm", "rmdir", "mv", "touch", "mkdir", "ln", "chmod", "chown", "chflags", "tee", "truncate",
              "dd", "install", "srm", "trash", "setfile", "mkfile"}
FIND_WRITES = {"-delete", "-exec", "-execdir", "-ok", "-okdir", "-fprint", "-fprint0", "-fprintf", "-fls"}
OPERATORS = {"&&", "||", ";", "|", "&", "\n", "(", ")", "|&", ";;"}
REDIRECTS = {">", ">>", ">|", "&>", "&>>", "<>"}
FORBIDDEN_FILES = re.compile(r"(\.(pro|probundle|mov|mp4|rvbible|plist)$|^resources/|^local/|(^|/)Theme$)", re.I)
COPYRIGHT_MARKERS = re.compile(r"^\+.*(21st Century King James|Deuel Enterprises|Biblica, Inc)", re.I)


def block(msg):
    print(f"BLOCKED by .claude/hooks/guard.py: {msg}", file=sys.stderr)
    sys.exit(2)


def strip_heredocs(cmd):
    """Drop heredoc bodies: text fed to a command is data, not commands."""
    out, lines, i = [], cmd.split("\n"), 0
    while i < len(lines):
        out.append(lines[i])
        m = re.search(r"<<-?\s*['\"]?(\w+)['\"]?", lines[i])
        i += 1
        if m:
            while i < len(lines) and lines[i].strip() != m.group(1):
                i += 1
            i += 1
    return "\n".join(out)


def tokenize(cmd):
    lex = shlex.shlex(cmd, posix=True, punctuation_chars="();<>|&\n")
    lex.whitespace = " \t\r"
    lex.whitespace_split = True
    lex.commenters = ""
    try:
        return list(lex)
    except ValueError:  # unbalanced quotes: fall back to a rough split
        return re.findall(r"&&|\|\||[;|&()\n]|>>|>|[^\s;|&()<>]+", cmd)


def segments(tokens):
    """Split tokens into simple commands; collect redirect targets per command."""
    segs, cur, redirs, i = [], [], [], 0
    while i < len(tokens):
        t = tokens[i]
        if t in OPERATORS:
            if cur or redirs:
                segs.append((cur, redirs))
            cur, redirs = [], []
        elif t in REDIRECTS or re.fullmatch(r"\d?>>?", t):
            if i + 1 < len(tokens):
                redirs.append(tokens[i + 1])
                i += 1
        else:
            cur.append(t)
        i += 1
    if cur or redirs:
        segs.append((cur, redirs))
    return segs


def strip_env(words):
    while words and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*=.*", words[0]):
        words = words[1:]
    if words and words[0] in ("sudo", "env", "command", "exec", "nohup", "time"):
        return strip_env(words[1:])
    return words


def git_parts(words):
    """Return (dir after -C or None, subcommand, args after the subcommand)."""
    i, cdir = 1, None
    while i < len(words) and words[i].startswith("-"):
        if words[i] == "-C" and i + 1 < len(words):
            cdir = words[i + 1]
            i += 2
            continue
        if words[i] == "-c" and i + 1 < len(words):
            i += 2
            continue
        i += 1
    sub = words[i] if i < len(words) else ""
    return cdir, sub, words[i + 1:]


def check_propresenter(first, words):
    """Reading ProPresenter's folders is fine; writing into them is not."""
    if not any(PP.search(w) for w in words):
        return
    flags = set(words)
    if first in WRITE_CMDS:
        block(f"{first} would change ProPresenter's folders; read them, copy out of them, never write")
    if first in ("cp", "ditto", "rsync", "scp"):
        dest = [w for w in words[1:] if not w.startswith("-")][-1:]
        if not dest or PP.search(dest[0]):
            block("copy destination is inside ProPresenter's folders")
    if first == "find" and FIND_WRITES & flags:
        block("find on ProPresenter's folders only without -delete/-exec/-ok/-fprint")
    if first == "plutil" and {"-convert", "-insert", "-replace", "-remove", "-create"} & flags:
        block("plutil would rewrite a ProPresenter file; use -p or -lint")
    if first == "sqlite3" and "-readonly" not in flags:
        block("sqlite3 on ProPresenter files only with -readonly")
    if first in ("sed", "perl") and any(w.startswith("-i") for w in words):
        block("in-place edit of a ProPresenter file")
    if first == "unzip" and "-d" in words:
        i = words.index("-d")
        if i + 1 < len(words) and PP.search(words[i + 1]):
            block("unzip destination is inside ProPresenter's folders")
    if first == "git":
        cdir, sub, _ = git_parts(words)
        if (cdir and PP.search(cdir)) or sub in ("clone", "init", "worktree", "archive"):
            block("git must not write into ProPresenter's folders")


def check_network(first, words):
    if first in NET_TOOLS:
        for w in words[1:]:
            m = re.match(r"^(?:[a-z]+://)?(?:[^@/\s]+@)?(\[[^\]]+\]|[^/:\s?#]+)", w, re.I)
            if m and not w.startswith("-") and LOCAL_HOST.match(m.group(1)):
                block("no calls to local-network services (ProPresenter's API is off-limits)")
    joined = " ".join(words).lower()
    if first == "osascript" and "propresenter" in joined:
        block("never control ProPresenter")
    if first == "open" and ("propresenter" in joined or re.search(r"\.(pro|probundle)\b", joined)):
        block("never open ProPresenter or a .pro file (the user runs every import)")


def check_git(words, cwd):
    cdir, sub, args = git_parts(words)
    repo = cdir or cwd
    if sub == "add" and ({"-f", "--force"} & set(args)):
        block("never force-add ignored files")
    if sub != "push":
        return
    if any(a in ("-f", "--force", "--mirror", "--all") or a.startswith("--force") for a in args):
        block("no force-push, --all or --mirror")
    pos = [a for a in args if not a.startswith("-")]
    refspecs = pos[1:]
    for r in refspecs:
        if r.startswith("+"):
            block("no force-push (+refspec)")
        dst = r.split(":")[-1]
        if dst in ("main", "refs/heads/main"):
            block("no direct push to main; merge through a pull request (gh pr merge)")
    ref = refspecs[0].split(":")[0] if refspecs else "HEAD"
    if ref == "HEAD" and not refspecs:
        cur = subprocess.run(["git", "-C", repo, "branch", "--show-current"], capture_output=True, text=True).stdout.strip()
        if cur == "main":
            block("no direct push to main; merge through a pull request (gh pr merge)")
    diff = ["git", "-C", repo, "diff", f"origin/main...{ref}"]
    names = subprocess.run(diff + ["--name-only", "--diff-filter=AM"], capture_output=True, text=True).stdout.split("\n")
    bad = [n for n in names if n and FORBIDDEN_FILES.search(n)]
    if bad:
        block(f"push would publish forbidden files: {' '.join(bad[:5])}")
    text = subprocess.run(diff + ["--", ".", ":(exclude).claude"], capture_output=True, text=True).stdout
    hits = [l for l in text.split("\n") if COPYRIGHT_MARKERS.search(l)][:3]
    if hits:
        block(f"push diff mentions copyrighted Bible text markers; check it: {hits}")


def main():
    try:
        cmd = json.load(sys.stdin).get("tool_input", {}).get("command", "")
    except Exception:
        return
    if not cmd:
        return
    if "GUARD_SELFTEST" in cmd:
        block("self-test sentinel")
    if PREFS.search(cmd):
        block("ProPresenter preference files hold passwords; never read or copy them")
    cwd = os.getcwd()
    try:
        for words, redirs in segments(tokenize(strip_heredocs(cmd))):
            if any(PP.search(r) for r in redirs):
                block("redirect into ProPresenter's folders")
            words = strip_env(words)
            if not words:
                continue
            first = os.path.basename(words[0])
            if first == "cd" and len(words) > 1:
                if PP.search(words[1]):
                    block("never cd into ProPresenter's folders; read them by absolute path")
                cwd = os.path.join(cwd, os.path.expanduser(words[1]))
                continue
            check_propresenter(first, words)
            check_network(first, words)
            if first == "git":
                check_git(words, cwd)
    except SystemExit:
        raise
    except Exception as e:  # a guard bug must not open a hole where it matters
        if PP.search(cmd) or re.search(r"\bpush\b", cmd):
            block(f"guard error ({e!r}); rephrase the command more simply")


main()
