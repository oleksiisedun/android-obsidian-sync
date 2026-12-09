# android-obsidian-sync

Two Bash scripts that sync an Obsidian vault through Git. No build step, no dependencies beyond `git`/`ssh`.

- `obsidian-sync` — the sync tool (`sync`, `status`, `log`, `schedule`, `help`). Runs on Termux (Android), Linux and macOS.
- `setup.sh` — one-shot Termux installer: packages, storage permission, SSH deploy key, clone, installs `obsidian-sync`, schedules it.
- `README.md` — user-facing install/usage docs.

## Commands

- `make check` — run after every edit: `bash -n` + `shellcheck` + `shfmt -d -i 2`. Must exit 0.
- `make fmt` — apply `shfmt` formatting.
- `setup.sh` only runs inside Termux; off-device, verify it with `make check`. Test `obsidian-sync` against a local bare repo with `OBSIDIAN_SYNC_VAULT=<clone>`.

## Constraints to keep in mind

- **Shipping**: users install via `curl` from `raw.githubusercontent.com/.../main`, so a push to `main` reaches users immediately.
- **Shebang**: keep `#!/usr/bin/env bash` in the repo. `setup.sh` rewrites line 1 of the installed copy to `$PREFIX/bin/bash` because the Android job scheduler has no `/usr/bin/env`.
- **Portability**: `obsidian-sync` must work on Termux, Linux and macOS — no GNU-only flags (macOS has no `timeout`; a fallback exists).
- **Never lose data**: conflicts are committed with `<<<<<<<` markers, or the local copy of a binary file is kept as `<file>.conflict-<stamp>`. Don't change this to drop either side.
- **Locking**: a single run at a time via `.git/obsidian-sync.lock` (stale after 30 min).
- `errline()` matches English git messages, hence `LC_ALL=C` at the top of `obsidian-sync`.
- `help` prints the leading `#` comment block of `obsidian-sync` — keep usage docs there.

## Conventions

- All user-facing text, comments and docs are in English.
- 2-space indent (`shfmt -i 2`); quote expansions; follow `shellcheck`.
- Log and commit timestamps are ISO (`YYYY-MM-DD HH:MM`).
