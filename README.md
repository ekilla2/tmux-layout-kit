# tmux-layout-kit

Versioned tmux layouts kept in TOML so session bootstrap is repeatable across machines. The entry point is `bin/tmux-up`; it reads `config/layouts.toml` and either prints the tmux commands or applies them.

## Motivation

Ad-hoc tmux sessions drift: window names, start directories, and focus change per machine. This repository keeps layouts as reviewable text and a small bash parser, so a session can be rebuilt from the same versioned file.

## Behavior

- `bin/tmux-up --list` prints layout names from `config/layouts.toml`.
- `--layout NAME` selects a layout; `--session NAME` overrides the session name (defaults to the layout name).
- The default mode is dry-run and prints one tmux command per line.
- `--apply` executes the commands only when the target session does not exist.
- Each layout needs `description`, `root`, and `windows`; `focus` is optional but must name a declared window.
- `root` may start with `~/`; it is expanded before tmux is called.
- Invalid TOML structure, unknown layouts, and unsafe session names exit non-zero.

## Usage

```sh
bin/tmux-up --list
bin/tmux-up --layout dev --session app
bin/tmux-up --layout review --apply
```

Dry-run output:

```text
tmux new-session -d -s dev -n editor -c /home/me/src/app
tmux new-window -t dev: -n shell -c /home/me/src/app
tmux new-window -t dev: -n logs -c /home/me/src/app
tmux select-window -t dev:editor
```

## Configuration

Layouts live under `[layouts.<name>]`. The parser intentionally supports the subset used here: table headers, quoted strings, and inline arrays of quoted strings. Comments after values are stripped.

## Caveats

The parser is not a general TOML implementation. Nested tables, multi-line arrays, and environment interpolation are out of scope. Applying a layout requires `tmux` on `PATH`; dry-run and tests do not.

## Tests

```sh
tests/run-tests.sh
```

Tests cover parsing, validation failures, CLI listing, dry-run command output, and unknown-layout handling.
