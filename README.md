# Herdr for Windows on ARM

[![Windows ARM64](https://github.com/MelchiorKokernoot/herdr-windows-arm/actions/workflows/install.yml/badge.svg)](https://github.com/MelchiorKokernoot/herdr-windows-arm/actions/workflows/install.yml)
[![WSL 2 on Ubuntu 24.04](https://img.shields.io/badge/WSL_2-Ubuntu_24.04-E95420)](#use-wsl-2)
[![Apache 2.0](https://img.shields.io/badge/license-Apache_2.0-555)](LICENSE)

Install the [Herdr CLI](https://github.com/herdrdev/herdr) and [desktop app](https://github.com/herdrdev/herdr-app) on a Windows 11 ARM laptop. **Works with WSL 2.** Keep your projects and coding agents in Ubuntu and manage their terminals from the Windows desktop.

This community installer uses official releases. Windows runs the x64 programs through emulation. Inside Ubuntu, [herdr-core](https://github.com/herdrdev/herdr-core) runs natively on ARM64.

## Install

Choose one command below. Run it in **Windows PowerShell** as your regular user. Close Herdr first if it's already installed.

### Windows terminals

```powershell
irm https://raw.githubusercontent.com/MelchiorKokernoot/herdr-windows-arm/refs/tags/v1.1.0/install.ps1 | iex
```

Open **Herdr** from Start or run `herdr` in a new terminal for the CLI. This command leaves existing WSL preferences alone.

### Use WSL 2

Start your distribution at least once and finish creating your Linux user. Check the name with `wsl.exe --list --verbose`. Replace `Ubuntu-24.04` below if yours differs.

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/MelchiorKokernoot/herdr-windows-arm/refs/tags/v1.1.0/install.ps1))) -Distro Ubuntu-24.04
```

This includes the Windows installation. The script installs a missing Linux core using Bash and curl in the selected distribution. It checks the full path with the desktop app before saving `wsl` and `core` in `settings.json`. This avoids a [WSL discovery problem](https://github.com/herdrdev/herdr-app/issues/1865) seen on Ubuntu 24.04.

Open Herdr and run `uname -m` in a new pane. On ARM64 Ubuntu you should see `aarch64`.

**Already installed?** To configure WSL without reinstalling the Windows programs, quit Herdr and run only the [WSL setup](scripts/setup-wsl.ps1).

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/MelchiorKokernoot/herdr-windows-arm/refs/tags/v1.1.0/scripts/setup-wsl.ps1))) -Distro Ubuntu-24.04
```

## What changes on your machine

| Component | Location or behavior |
| --- | --- |
| [CLI](scripts/install-cli.ps1) | Versioned releases under `%USERPROFILE%\.herdr`, added to your user PATH |
| [Desktop app](scripts/install-app.ps1) | `%LOCALAPPDATA%\Programs\herdr-app`, Start menu and user PATH |
| Windows core | Reuses an existing core or installs one under `%LOCALAPPDATA%\Programs\herdr-core` |
| Optional Linux core | `~/.local/bin/herdr-core` for the default user in the chosen distribution |

If WSL setup changes existing preferences, it prints the backup path. To undo the change, close Herdr and restore the backup over `settings.json` in the same folder. The default folder is `%USERPROFILE%\.config\herdr-app`. For a first installation without a backup, remove the `wsl` and `core` keys to use Windows again.

## Inspect or run locally

The commands above download and execute PowerShell. The [entry point](install.ps1) verifies downloaded helpers with SHA-256. Each helper checks its release archive before extraction. No upstream installer scripts run. A clean install uses CLI `0.9.5`, App `0.1.21` and Core `0.1.23`. Reinstalling can replace a newer app or CLI with these versions. Existing cores are reused, and subsequent updates by Herdr are independent.

The initial command trusts GitHub and the release tag. To inspect the files first, download [the tagged source](https://github.com/MelchiorKokernoot/herdr-windows-arm/archive/refs/tags/v1.1.0.zip), extract it and open PowerShell in that folder.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -Distro Ubuntu-24.04
```

Omit `-Distro Ubuntu-24.04` to skip WSL. No Rust toolchain or separate fork checkouts are required.

## Tests and alerts

[CI](.github/workflows/install.yml) runs on changes and Mondays at 05:23 UTC. Windows 11 ARM64 tests installation, reinstallation and the Start menu shortcut. [Simulated failures](tests/wsl.ps1) check settings preservation. A separate Windows Server 2025 x64 job runs the desktop app's connection check against a real Ubuntu 24.04 WSL 2 distribution, verifies the saved Linux core and runs setup again. It does not automate the GUI.

On a failed scheduled run, GitHub Actions opens an issue assigned to the maintainer or comments on the outstanding issue with a fresh mention and the run link. Close the issue once resolved. To verify delivery, select **Actions → Windows ARM64 → Run workflow** and enable **Send a public test issue**. Check your [notification settings](https://github.com/settings/notifications) for mentions and assignments. A disabled workflow cannot send alerts.

## Maintenance

For new runtime versions, compare the [CLI](https://herdr.dev/latest.json), [app](https://releases.herdr.dev/app/latest.json) and [core](https://releases.herdr.dev/core/latest.json) manifests with the corresponding scripts. Update archive URLs, SHA-256 values and the expected version in CI. Refresh helper hashes in `install.ps1` using `Get-FileHash scripts/*.ps1 -Algorithm SHA256`. Update the tag in this README and `install.ps1`, add a [changelog](CHANGELOG.md) entry and tag the tested commit.

## License and credits

The CLI and desktop installation scripts are adapted from [Herdr](https://github.com/herdrdev/herdr/blob/fc0f99a5c54e40e60270c4f91c20ebaef03bb924/distribution/install.ps1) and [Herdr App](https://github.com/herdrdev/herdr-app/blob/3b155aa71d8945d8fc3c5fbeb2be9ac711ce7885/distribution/install.ps1). Windows core installation is adapted from [Herdr Core](https://github.com/herdrdev/herdr-core/blob/74d904e41df36f1470cdd4cbf9c8442e0b76064d/distribution/install.ps1). This independent project is licensed under [Apache 2.0](LICENSE). The release archives come from upstream and retain their own licenses and notices.
