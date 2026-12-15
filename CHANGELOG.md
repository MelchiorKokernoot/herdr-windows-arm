# Changelog

## v1.1.0

- Pin helper hashes and release archives for the Windows CLI, desktop app and both Windows and Linux cores. The installer targets stable releases only.
- Include the Apache 2.0 license in the PowerShell entry point.
- Check real WSL 2 setup on Windows Server alongside ARM64 installation tests.
- Notify the maintainer through GitHub Issues on weekly regression failures.

## v1.0.0

- Install the official CLI, desktop app and core on Windows 11 ARM64 from a single PowerShell entry point.
- Retry the stable CLI manifest through upstream GitHub if herdr.dev is unavailable.
- Optionally install the Linux core in WSL 2 and verify its path before changing desktop preferences.
- Check Windows installation and reinstallation weekly on ARM64.
