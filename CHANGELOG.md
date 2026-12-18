# Changelog

## Unreleased

- Add `cpu-status.sh` to list core/thread state, the unlocked cores and their last test result.
- Highlight the modded-BIOS route in chapter 7.
- Document unlocking all 8 cores (`ALLOWED_CORES="3 7"`) and the modded-BIOS option with its CCX rules; add a test for the 8-core case.

## 1.0.0 - 2026-12-18

First public release of the guide as a repository.

- Translated the whole guide, scripts, units and logs to English (original Italian snapshot kept in the first commit's history).
- Split the single README into chapters under `docs/`.
- Renamed files for clarity (`sensors.conf` -> `nct6687-options.conf`, `nct6683.conf` -> `nct6687-modules-load.conf`, etc.) and moved scripts to `scripts/`, units to `systemd/`.
- Scripts: English messages (`restore` instead of `ripristina`, `ALLOWED_CORES` instead of `CORE_PERMESSI`), usage headers, ShellCheck-clean, environment hooks for offline testing, `cutest` output now `wrong values`/`Effective CUs`.
- `tuner.sh` no longer takes the sudo password in an environment variable: run it with `sudo`.
- `cpu-core-test.sh` now exits with the stress-ng exit code.
- Third-party `bc250-cu-live-manager` is no longer vendored (no upstream license); `install-cu-manager.sh` fetches a pinned commit and verifies its SHA-256.
- Added offline test-suite, Makefile, CI (ShellCheck, build, tests), MIT license, issue templates.
- Documented the fan-service install steps that were missing.
