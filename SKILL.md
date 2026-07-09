---
name: claude-session-miner
description: >-
  Mine your own Claude Code session transcripts and distill durable insights (ideas,
  decisions, pendings, facts) into a local NDJSON inbox so a knowledge base or memory
  system can consume them. Use when the user says "mine my Claude sessions", "extract
  insights from my transcripts", "consolidate what I did", "feed my agent memory from my
  chats", or wants a scheduled/automatic recap of recent Claude Code work. Reads
  ~/.claude/projects/*/*.jsonl; writes only the NDJSON inbox + a dedup registry.
---
# claude-session-miner — sessions → durable insights (NDJSON)

Turns this machine's Claude Code session transcripts into a stream of durable, actionable
**insights** (one JSON object per line), deduped so each transcript is mined once. Built to
run on a schedule and feed a downstream knowledge base or agent memory.

## When to use
- "Mine / consolidate / recap my recent Claude Code sessions."
- "Feed my assistant's memory from my chat transcripts."
- Setting up a recurring (daily) automatic recap of what you worked on.

## Procedure
1. **Enumerate** `~/.claude/projects/*/*.jsonl` (override with `MINER_TRANSCRIPTS_GLOB`),
   newest first; take the most recent `MINER_MAX_FILES` not already in the dedup registry
   `<inbox>/.processed_<host>.txt`.
2. **Digest** each transcript with `digest.py` (0 API tokens — user/assistant turns only,
   tool noise skipped). Read the digest, not the raw JSONL.
3. **Extract** up to ~8 durable points per conversation: `idea | decision | pending | fact`.
   Skip greetings, filler, and play-by-play. Skip conversations with no durable signal.
4. **Write** each point as one NDJSON line to `<inbox>/<host>_<YYYY-MM-DD>.ndjson`
   (schema below), then append processed basenames to the dedup registry.

## Output schema (one JSON object per line)
`{"kind":"idea|decision|pending|fact","text":"<one specific sentence>","topic":"<2-4 words>","agent":"<folder/project>","source_file":"<the .jsonl name>","host":"<host>","ts":"<ISO UTC>"}`

## Guardrails
- Only READ transcripts; only WRITE the NDJSON + dedup registry. Touch nothing else.
- Dedup by `source_file`; never re-mine a registered file.
- **Privacy:** capture durable facts, never sensitive specifics (amounts, IDs, birthdates,
  secrets, tokens, PII). Generalize when in doubt.

## Run it
- **Once, by hand:** `bash bin/run-miner.sh`
- **On a schedule:** wire `bin/run-miner.sh` into cron / launchd / systemd (see README +
  `launchd/com.example.claude-session-miner.plist`).

The full copy-paste prompt the headless run uses lives in `bin/PROMPT.md`.
