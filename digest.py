#!/usr/bin/env python3
"""
digest.py - deterministic transcript reader for Claude Session Miner (0 API tokens).

Reads Claude Code session transcripts (`~/.claude/projects/*/*.jsonl`) and emits a
compact, human/LLM-readable digest of the user/assistant turns only (tool_use and
tool_result blocks are ignored). The miner agent reads this digest instead of the
raw JSONL, so it spends tokens on extraction - not on parsing megabytes of tool noise.

Usage:
    python3 digest.py --from filelist.txt        # one transcript path per line
    python3 digest.py a.jsonl b.jsonl ...         # explicit paths

User turns are shown in full (capped); assistant turns are truncated hard, since the
signal for durable insights usually lives in what the human said.
"""
import json
import os
import sys

USER_CAP = int(os.environ.get("MINER_USER_CAP", "1200"))
ASSISTANT_CAP = int(os.environ.get("MINER_ASSISTANT_CAP", "350"))


def block_text(content):
    """Extract only text blocks from a message's content (str or list of blocks)."""
    if isinstance(content, str):
        return content
    parts = []
    if isinstance(content, list):
        for b in content:
            if isinstance(b, dict) and b.get("type") == "text":
                parts.append(b.get("text", ""))
    return "\n".join(parts)


def iter_turns(path):
    """Yield (role, text) for user/assistant turns, skipping tool + command noise."""
    with open(path, errors="replace") as fh:
        for line in fh:
            line = line.strip()
            if not line:
                continue
            try:
                obj = json.loads(line)
            except Exception:
                continue
            t = obj.get("type")
            if t not in ("user", "assistant"):
                continue
            msg = obj.get("message", {})
            if not isinstance(msg, dict):
                continue
            text = block_text(msg.get("content")).strip()
            if not text:
                continue
            head = text[:40]
            if text.startswith("<") and (
                "system-reminder" in head or "command-name" in head or "local-command" in head
            ):
                continue
            yield t, text


def digest(path):
    proj = os.path.basename(os.path.dirname(path))
    out = ["\n" + "=" * 80, f"FILE: {os.path.basename(path)}", f"PROJ: {proj}"]
    n = 0
    try:
        for role, text in iter_turns(path):
            n += 1
            if role == "user":
                if len(text) > USER_CAP:
                    text = text[:USER_CAP] + " …"
                out.append(f"\n[U] {text}")
            else:
                if len(text) > ASSISTANT_CAP:
                    text = text[:ASSISTANT_CAP] + " …"
                out.append(f"[a] {text}")
    except Exception as e:  # noqa: BLE001 - best-effort digest, never abort the batch
        out.append(f"ERR {e}")
    out.append(f"\n(turns: {n})")
    return "\n".join(out)


def main(argv):
    if len(argv) >= 2 and argv[0] == "--from":
        with open(argv[1]) as fh:
            files = [ln.strip() for ln in fh if ln.strip()]
    else:
        files = argv
    if not files:
        print("usage: digest.py --from filelist.txt | digest.py a.jsonl b.jsonl ...", file=sys.stderr)
        return 2
    for f in files:
        print(digest(f))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
