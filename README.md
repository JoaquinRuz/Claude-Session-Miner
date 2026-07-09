# 🪏 Claude Session Miner

**Mine your own Claude Code session transcripts and distill them into durable insights -
one NDJSON line at a time - so a knowledge base or agent memory can consume them.**

Claude Code already logs every session as JSONL under `~/.claude/projects/`. That history
is gold, but it's buried in tool-call noise. Claude Session Miner reads those transcripts,
keeps only what you and the assistant actually *said*, and extracts the **durable points**:
ideas, decisions, pendings, and facts about you and your systems. Each point is appended as
a single JSON object to a local inbox, deduped so every transcript is mined exactly once.

Point it at a synced folder and it becomes a feeder for a central "second brain" that runs
elsewhere. Run it on a schedule and you get a hands-off daily recap of everything you worked
on in Claude Code.

```
~/.claude/projects/*/*.jsonl  ──digest (0 tokens)──▶  LLM extract  ──▶  <inbox>/<host>_<date>.ndjson
        transcripts                user/assistant only        durable points        deduped, append-only
```

## ⚡ Fastest start - paste this into your AI

Open Claude Code (or any coding agent with shell access) and paste the block below. It clones,
runs, and (with your OK) schedules the miner for you - no manual steps.

```text
Set up "Claude Session Miner" on this machine for me, end to end:

1. Clone https://github.com/JoaquinRuz/Claude-Session-Miner.git into a normal LOCAL path
   (e.g. ~/GitHub) and cd into it. Do NOT put it on a synced cloud folder.
2. Run one mining pass now: `bash bin/run-miner.sh`. Then show me the NDJSON it produced
   under ~/claude-session-insights/ and summarize what it captured.
3. If that worked, offer to schedule it to run DAILY at 04:15 local time using this OS's
   scheduler - on macOS, fill the absolute paths into
   launchd/com.example.claude-session-miner.plist, copy it to ~/Library/LaunchAgents/, load
   it with launchctl, and confirm it's registered; on Linux, add the cron line from the
   README. Ask me before enabling any schedule.
4. Tell me exactly where my insights will accumulate and how to read them later.

Requirements to check first: the `claude` CLI is on PATH and I have transcripts under
~/.claude/projects/. If a step fails, stop and tell me what's missing.
```

> Prefer to drive it yourself? See [Quick start](#quick-start) below, or the
> [run-in-any-session prompt](#copy-paste-prompt-run-the-miner-in-any-claude-code-session).

## Features

- **Cheap by construction.** A deterministic `digest.py` (0 API tokens) strips tool noise
  first; the model only pays to *extract*, not to parse megabytes of JSONL.
- **Deduped.** A per-host registry (`.processed_<host>.txt`) means each run only mines the
  transcripts you haven't seen - ideal for a recurring job.
- **Structured output.** Uniform NDJSON (`kind / text / topic / agent / source_file / host /
  ts`) that any downstream tool can import.
- **Privacy guard.** The prompt instructs the miner to capture durable facts but never copy
  secrets, tokens, or PII into an insight.
- **Schedule-ready.** Ships a launchd example; works equally under cron or systemd.
- **Read-only by contract.** The miner only reads transcripts and writes the NDJSON inbox +
  its dedup registry. It touches nothing else.

## Requirements

- The [Claude Code](https://claude.com/claude-code) CLI (`claude`) on your `PATH`.
- Python 3.8+ (standard library only).
- Existing session transcripts under `~/.claude/projects/` (i.e. you've used Claude Code).

## Quick start

```bash
git clone https://github.com/JoaquinRuz/Claude-Session-Miner.git
cd Claude-Session-Miner

# (optional) configure paths/model - otherwise sane defaults are used
cp config.example.env config.env   # then edit

# run one mining pass now
bash bin/run-miner.sh

# see what it produced (default inbox)
ls ~/claude-session-insights/
```

The output inbox gets a dated NDJSON file, e.g. `~/claude-session-insights/my-laptop_2026-07-09.ndjson`:

```json
{"kind":"decision","text":"Standardized on a Team plan with premium seats instead of pay-per-token API billing.","topic":"assistant plan","agent":"acme-ops","source_file":"7f0a2c11-....jsonl","host":"my-laptop","ts":"2026-07-09T16:44:02Z"}
```

See [`examples/sample-insights.ndjson`](examples/sample-insights.ndjson) for more.

## Configuration

Every value is optional. Resolution order: **environment > `config.env` > defaults**.

| Variable | Default | Purpose |
|---|---|---|
| `MINER_TRANSCRIPTS_GLOB` | `~/.claude/projects/*/*.jsonl` | Which transcripts to mine |
| `MINER_INBOX` | `~/claude-session-insights` | Where NDJSON + registry + logs go |
| `MINER_MAX_FILES` | `20` | Most-recent unprocessed transcripts per run |
| `MINER_MODEL` | `claude-opus-4-8` | Model for extraction (see below) |
| `MINER_HOST` | short hostname | Label in filenames and the `host` field |
| `MINER_CLAUDE_BIN` | auto (`which claude`) | Absolute path to the CLI under bare cron/launchd |
| `MINER_ALLOWED_TOOLS` | `Bash Read Write Edit Glob Grep` | Tools the headless run may use |

### Which model?

`claude-opus-4-8` is the default - it gives the best extraction quality. For a **cost-sensitive
daily job**, `claude-sonnet-5` is a strong, cheaper alternative:

```bash
MINER_MODEL=claude-sonnet-5 bash bin/run-miner.sh
```

## Schedule it (daily)

### macOS (launchd)

Edit the paths in [`launchd/com.example.claude-session-miner.plist`](launchd/com.example.claude-session-miner.plist),
then:

```bash
cp launchd/com.example.claude-session-miner.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.example.claude-session-miner.plist
launchctl list | grep claude-session-miner   # verify it loaded
```

It runs daily at **04:15** local time. On a laptop asleep at 04:15, launchd fires the job at
the **next wake** instead - so it runs once when you next open the machine that day. launchd
does not wake the machine on its own; add a `pmset repeat wake` schedule if you need an
exact-time run.

> **Keep the wrapper on local disk.** If `bin/run-miner.sh` or `bin/PROMPT.md` live on a
> cloud-synced folder, the sync client may offload them ("online-only") and a scheduler
> won't be able to read them. Clone the repo to a normal local path; only `MINER_INBOX`
> should point at a synced folder if you want the insights picked up elsewhere.

### Linux (cron)

```cron
15 4 * * *  /bin/bash /path/to/Claude-Session-Miner/bin/run-miner.sh
```

## Use it as a Claude Code skill

The repo doubles as a [Claude Code skill](SKILL.md). Copy it into your skills folder to invoke
the mining flow on demand from any session:

```bash
mkdir -p ~/.claude/skills/claude-session-miner
cp SKILL.md digest.py ~/.claude/skills/claude-session-miner/
cp -r bin ~/.claude/skills/claude-session-miner/
```

Then ask Claude Code to *"mine my recent Claude sessions"* and it will follow `SKILL.md`.

## Copy-paste prompt (run the miner in any Claude Code session)

Don't want the wrapper? Paste this into a Claude Code session and it will do one pass:

```text
You are the Claude Session Miner. Mine my own Claude Code session transcripts and distill
durable insights into a local NDJSON inbox. Run non-interactively.

1. List ~/.claude/projects/*/*.jsonl, newest first. Take the 20 most recent that are NOT in
   the dedup registry ~/claude-session-insights/.processed_<host>.txt (<host> = short
   hostname; create the folder/file if missing). Append processed basenames when done.
2. For each, read only the user/assistant turns (ignore tool_use/tool_result). Extract up to
   ~8 durable points: ideas / decisions / pendings / facts about me or my systems. No filler.
3. Append each point as one JSON line to ~/claude-session-insights/<host>_<YYYY-MM-DD>.ndjson:
   {"kind":"idea|decision|pending|fact","text":"<one specific sentence>","topic":"<2-4 words>",
    "agent":"<folder/project>","source_file":"<the .jsonl name>","host":"<host>","ts":"<ISO UTC>"}
Rules: only READ transcripts and WRITE the NDJSON + registry; dedup by source_file; NEVER put
secrets, tokens, or PII into an insight - capture the durable fact, not the sensitive specifics.
Report how many insights you wrote, from how many conversations.
```

## How it works

1. **`bin/run-miner.sh`** resolves config, then invokes the Claude Code CLI headless
   (`claude -p`) with the prompt in **`bin/PROMPT.md`**.
2. The agent lists transcripts, skips anything in the dedup registry, and calls
   **`digest.py`** to get a compact, token-free view of each conversation.
3. It extracts the durable points and appends them as NDJSON to the dated inbox file, then
   records the processed transcripts.

## License

[MIT](LICENSE) © 2026 Joaquín Ruz
