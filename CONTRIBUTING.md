# Contributing

Hardware reports are the most valuable contribution: every BC-250 is different. Open an issue with the **Hardware report** template (board/BIOS, what you changed, how long you tested, outcome, kernel log lines).

For code or docs changes:

1. Keep the guide and the scripts in sync (a changed flag or file name must be updated in `docs/` too).
2. `make lint` and `make test` must pass. Add a test in `tests/run.sh` for any script logic you change.
3. Scripts must stay POSIX-sane bash, ShellCheck-clean, and keep their `Test hooks` environment overrides so they remain testable off-hardware.
4. Do not commit third-party scripts without a clear license; reference them with a pinned commit and a checksum instead (see `scripts/install-cu-manager.sh`).
5. Never present a value as "stable" unless it was validated in games, not only with `cutest`. Say how long and on what.
