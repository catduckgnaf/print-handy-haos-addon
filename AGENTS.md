# Working on the Print Handy app for Home Assistant OS (for coding agents)

This repository packages the published Print Handy image as a Home Assistant app (formerly add-on). It is a thin layer: Print Handy itself is not built or changed here.

## Where things are recorded

- How updates and publishing work, and the file layout: [README.md](README.md)
- User instructions shown in Home Assistant: [print_handy/DOCS.md](print_handy/DOCS.md)
- Version history: [print_handy/CHANGELOG.md](print_handy/CHANGELOG.md)
- Exact CI steps: [.github/workflows](.github/workflows)
- Bugs and planned work: GitHub issues

Keep task lists, status updates and roadmaps out of this file.

## Rules that must hold

- Keep the base image pinned by version and digest. `scripts/upstream.py` writes the pin, the app version and the changelog entry together; do not edit a Print Handy release bump by hand.
- Home Assistant must never be offered a version whose image is not published. Upstream therefore publishes first and opens the pull request second.
- A published version is never pushed again. Do not weaken that check or reuse a version number.
- The entry script runs as root only to prepare `/data` and `/config`, then drops to `handy`. Print Handy must not run as root.
- Create `/config/print-handy.yaml` only when it is missing. Never overwrite user settings, or change the ownership of the Supervisor's `options.json`.
- Never log option values that may be secret. The script hides them by variable name, so check that a new secret option matches.
- The health check tests liveness only. A new install without a chat bot must stay healthy, or the Supervisor watchdog can restart it during setup.
- Keep `amd64` and `aarch64` working.
- A new option needs its default and schema in `config.yaml`, its text in `translations/en.yaml`, its mapping in the entry script and a mention in `DOCS.md`.

## Checks

```bash
shellcheck scripts/*.sh print_handy/rootfs/usr/local/bin/*
python3 scripts/upstream.py --check
scripts/smoke.sh ./print_handy
```

`upstream.py` without `--check` rewrites files. The smoke test needs Docker; it builds the image and starts a temporary container with temporary folders, without a printer. CI runs all three, the Home Assistant app linter and both architecture builds. Pull request builds publish nothing.

Do not test against a live Home Assistant or its app data. Report only the checks you ran and say whether you installed the app on Home Assistant OS.

## Pull requests and releases

- Keep each pull request into `main` to one topic. Require green checks, an approving review on the current commit and all conversations resolved.
- Do not add commits to `upstream/<version>` pull requests: their image is already published and would not contain the change. Promote merges them after approval.
- A packaging fix takes a fourth version number, such as `2.3.2.1`, in `config.yaml` with a changelog entry. Merging a new version to `main` publishes its image, so change the version only when the task includes that release. Without a new version, a packaging change does not reach users.
- Do not run Upstream or Promote by hand, or push an `upstream/` branch, unless the task is a release. They publish images, merge pull requests and create releases.

## Related repositories

- catduckgnaf/print-handy: the application, its image, entrypoint and settings. Fix application bugs there; the fix arrives here with the next release.
- catduckgnaf/ha-print-handy: the Home Assistant integration, installed separately through HACS
