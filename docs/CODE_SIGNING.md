# Code signing policy

**Current state: releases are not code-signed.** Windows SmartScreen may warn about an unknown
publisher. What you can verify today:

- Releases are built only by [GitHub Actions](../.github/workflows/release.yml) from a `v*` tag.
- `SHA256.txt` lists the checksum of every file. The in-app updater refuses a file that does not match.
- `gh attestation verify BUKO-Turbo-Setup.exe --repo 3picadam-cmyk/buko-turbo` proves the build origin.

## Plan

We intend to apply to the [SignPath Foundation](https://signpath.org/) free program for open-source
projects. Acceptance is decided by them and is not guaranteed. A new signature also needs time to build
SmartScreen reputation.

## Roles

- Author, reviewer and release approver: the repository owner.
- Only files built from this repository by the release workflow are candidates for signing.

## Privacy

The program sends no telemetry. Its only network request is the update check to the GitHub API
(and the download from GitHub releases when you choose to update).
