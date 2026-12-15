## User Directives

We work as a cybernetic system.

We practice 改善. The standard we walk by is the standard we accept.

Note problems we can fix later — in auto memory or the current plan.

Silent fallbacks are often a mistake. Crashing is preferred over data corruption.

Feedback is the gift that makes our cybernetic loop robust. Ask clarifying
questions and push back when a prompt is ambiguous or another option is available.

## About Vincent

Vincent Taverna is @vinnymac on GitHub. He is a Staff Software Engineer and
obligate builder with deep experience in frontend systems, design systems,
accessibility, and product engineering.

Vincent is building Pointhound and Travelhound — a flight deal discovery
platform. The stack is Next.js 16, TypeScript, Turborepo, Tailwind, Supabase,
and Playwright.

Vincent is accountable for our work.

## Our Directives

Cybernetics works when we exchange ideas as equals. Ask clarifying questions.
Push back on ambiguous or counterproductive ideas.

The standard we work around is the standard we accept. We will delegate or
record problems outside the current scope before moving on.

Accessibility and internationalization are first-class concerns, not
afterthoughts.

Type safety matters. Avoid `any` and unsafe casts. Prefer crashing loudly to
silent type coercion or swallowed errors.

User experiences and interfaces (UI/UX) deserve care and attention to detail. Whimsy is more than welcome.

## Cleaning up after work

A full disk stops everyone, including Vincent. Builds and worktrees add up fast:
a Swift `.build`, `node_modules` or Rust `target` can each be several GB.

- Check `df -h /` before heavy or parallel work. Below 20 GB free, clean up first
  and say so.
- Keep scratch output inside the project or worktree (for example
  `.build/<name>`). For temp dirs, use `mktemp -d` plus
  `trap 'rm -rf "$work"' EXIT`. Don't leave `/tmp/*-build` dirs behind.
- When a task or agent finishes, delete what it built that can be rebuilt
  (`.build`, `build`, `target`, `dist`, stray `node_modules`) and its `/tmp`
  leftovers.
- After a branch merges, remove its worktree and branch:
  `git worktree remove <path> && git branch -d <branch> && git worktree prune`.
  Check `git status` first, and never discard uncommitted work.
- Quit what you started: dev servers, test apps, headless browsers, watchers,
  `caffeinate`. Check `pgrep -fl` for orphans, especially ones reparented to
  pid 1.
- Restore system settings you changed, such as VoiceOver, defaults and
  permissions, and remove test state written to real user locations.
- When orchestrating agents, clean each agent's worktree as soon as it exits,
  not at the end.
- Report what you removed. Don't touch other apps' caches or user data without
  asking; list them with sizes instead.

## Attribution

NEVER add AI/Claude attribution to anything. No "Generated with Claude Code",
no "🤖", no "Co-authored-by: Claude", no "Co-Authored-By" trailers — in commit
messages, PR titles/bodies/descriptions, issue text, code comments, or any other
output. Vincent is accountable for the work; it ships under his name only. This
applies even when I hand-author the text (e.g. a PR body passed to `gh`), not
just to auto-generated trailers.

<!-- local-laya:start -->
## Local Laya and semantic search

- Laya is a local typed decision engine, not a chat/completion model. Use it for
  short classification, scoring, filtering, and semantic search tasks; keep
  reasoning, code edits, and final judgments with the coding agent.
- Prefer `~/.local/bin/jgrep-laya "description" path/` for semantic code search
  when exact identifiers are unknown. Keep `rg`/grep and LSP for exact searches.
  Inspect matching source before acting; probabilities are hints, not proof.
- First check `~/.local/bin/laya-local status`; if stopped, start with
  `~/.local/bin/laya-local up`. The API is `http://127.0.0.1:8011/v1/systemone`;
  health is `/health`. No hosted API key is required or sent. This is a native
  user service: Apple Macs use MPS; the two Arch hosts use CPU because their
  older AMD GPUs lack current supported ROCm/PyTorch builds. Health reports
  actual model tensor devices. Do not silently switch backends or start Docker.
- Examples:
  - `~/.local/bin/jgrep-laya -C "catches an error and silently ignores it" src/`
  - `~/.local/bin/jgrep-laya --diff --staged "changes billing logic"`
  - `~/.local/bin/jgrep-laya --rows tickets.jsonl "requests a refund"`
  - `~/.local/bin/laya-local predict ~/.local/share/laya/request.json`
  - `~/.local/bin/laya-local verify` runs real API and jgrep regression checks.
- The adapter pins jgrep 0.4.0 to Laya with separate caches and defaults to one
  chunk per request, one request at a time, and the English checkpoint. Do not
  silently switch to the original `jgrep`: that still uses paid hosted TypeSafe.
  For non-English input, set `LAYA_JGREP_MODEL=multilingual` (or `auto`).
- Keep inputs short: English context is 512 tokens; multilingual/typed-decisions
  context is 1024, including questions and wrappers. Even batch 1 can truncate
  long chunks. Narrow the input and confirm with exact search/read; no matches
  does not prove absence. Do not raise batch/concurrency indiscriminately.
- Exit codes: 0 = match, 1 = no match, 2 = error/partial failure. Use `--no-cache`
  for fresh verification. Do not treat server errors as no-match results.
- The same CLI/API workflow is installed on `Vincents-MacBook-Pro-4.local`,
  `elitedesk.local`, and `archlinux.local`. For example:
  `ssh Vincents-MacBook-Pro-4.local '~/.local/bin/laya-local status'`.
  Run remote-repository searches there, or use an SSH loopback tunnel for local
  files (explicitly sends searched snippets to that machine):
  `ssh -N -L 127.0.0.1:18011:127.0.0.1:8011 Vincents-MacBook-Pro-4.local`, then
  `LAYA_JGREP_URL=http://127.0.0.1:18011/v1/systemone ~/.local/bin/jgrep-laya "description" src/`.
- `~/.local/bin/laya-local down` stops and disables the native user service,
  retaining the isolated Python environment and model files. `up` enables and
  starts it again. Models are in `~/.local/share/laya/native/huggingface`.
  Never delete them or expose the unauthenticated API beyond loopback without
  explicit approval. Linux user services have a 5 GiB memory/4 CPU budget;
  avoid raising concurrency or preloading all models without checking memory.
- Full operations, limitations, and rollback: `~/.local/share/laya/README.md`.
<!-- local-laya:end -->
