# SPDX-License-Identifier: Apache-2.0
# Adapted from the Windows ARM fork's WSL probe. Only save a verified guest path.
param([Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Distro)
$ErrorActionPreference = 'Stop'
$app = Join-Path $env:LOCALAPPDATA 'Programs\herdr-app\herdr-app.exe'
if (!(Test-Path -LiteralPath $app)) { throw 'Install Herdr App on Windows first.' }

$guestHome = wsl.exe -d $Distro --cd '~' -e printenv HOME
if ($LASTEXITCODE -ne 0 -or $guestHome -isnot [string] -or $guestHome -notmatch '^/') {
    throw "Cannot read HOME in $Distro. Check wsl.exe --list --verbose."
}
$core = "$guestHome/.local/bin/herdr-core"
wsl.exe -d $Distro --cd '~' -e test -x $core
if ($LASTEXITCODE -eq 1) {
    Write-Host "Installing the Linux core in $Distro..."
    # Encode the script so Windows argument quoting cannot change the shell program.
    $script = @'
set -eu
arch=$(uname -m)
case "$arch" in
    aarch64) hash=7ea2d4a3ed1d5b8b93331f72666aabf6e219dc73c1791a84ab4ff4a6ef93483d ;;
    x86_64) hash=c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d ;;
    *) echo "Unsupported WSL architecture: $arch" >&2; exit 1 ;;
esac
bin="$HOME/.local/bin"
mkdir -p "$bin"
tmp=$(mktemp -d "$bin/.herdr.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
curl --proto '=https' -fsSL "https://releases.herdr.dev/core/0.1.23/herdr-core-linux-$arch.tar.gz" -o core.tar.gz
echo "$hash  core.tar.gz" | sha256sum -c -
tar -xzf core.tar.gz
chmod 755 herdr-core
./herdr-core --version
ln herdr-core "$bin/herdr-core"
if ! command -v hc >/dev/null && [ ! -e "$bin/hc" ] && [ ! -L "$bin/hc" ]; then
    ln -s herdr-core "$bin/hc"
fi
'@
    $payload = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($script.Replace("`r", "")))
    wsl.exe -d $Distro --cd '~' -e bash -c 'set -eo pipefail; base64 -d <<< $1 | bash' bash $payload
    if ($LASTEXITCODE) { throw "Core installation failed in $Distro." }
} elseif ($LASTEXITCODE) { throw "Could not check $core in $Distro." }
wsl.exe -d $Distro --cd '~' -e $core --version
if ($LASTEXITCODE) { throw "Cannot run $core in $Distro." }

$oldHome = $env:HERDR_APP_HOME
$appHome = if ($oldHome) { $oldHome } elseif ($env:XDG_CONFIG_HOME) {
    Join-Path $env:XDG_CONFIG_HOME 'herdr-app'
} else { Join-Path $env:USERPROFILE '.config\herdr-app' }
$tmp = Join-Path ([IO.Path]::GetTempPath()) "herdr-wsl-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $env:HERDR_APP_HOME = $tmp
    Set-Content "$tmp\link.js" 'export function handleLink() {}' -Encoding ASCII
    $settings = @{ wsl = $Distro; core = $core }
    [IO.File]::WriteAllText("$tmp\settings.json", ($settings | ConvertTo-Json))
    $result = Start-Process -FilePath $app -ArgumentList "check `"$tmp`"" -WorkingDirectory $env:TEMP -PassThru -NoNewWindow -RedirectStandardOutput "$tmp\out" -RedirectStandardError "$tmp\err"
    try {
        # Wait only for the app, not for long-lived descendants started by WSL.
        $handle = $result.Handle
        if (!$result.WaitForExit(70000)) {
            $result.Kill()
            throw 'Herdr timed out checking WSL. Settings unchanged.'
        }
        Get-Content "$tmp\out", "$tmp\err"
        if ($result.ExitCode -ne 0) { throw 'Core check failed. Settings unchanged.' }
    } finally { $result.Dispose() }
} finally {
    $env:HERDR_APP_HOME = $oldHome
    try { Remove-Item -LiteralPath $tmp -Recurse -Force }
    catch { Write-Warning "Could not clean up temporary files in $tmp" }
}

$path = Join-Path $appHome 'settings.json'
if (Test-Path -LiteralPath $path) {
    $current = [IO.File]::ReadAllText($path) | ConvertFrom-Json
    if ($current -isnot [pscustomobject]) { throw "Invalid settings in $path" }
    if ($current.wsl -ceq $Distro -and $current.core -ceq $core) {
        Write-Host "Herdr already uses $core in $Distro."
        return
    }
    $current | Add-Member -NotePropertyName wsl -NotePropertyValue $Distro -Force
    $current | Add-Member -NotePropertyName core -NotePropertyValue $core -Force
    $backup = "$path.$([guid]::NewGuid()).bak"
    [IO.File]::WriteAllText("$backup.tmp", ($current | ConvertTo-Json -Depth 100))
    [IO.File]::Replace("$backup.tmp", $path, $backup)
    Write-Host "Backup: $backup"
} else {
    [IO.Directory]::CreateDirectory($appHome) | Out-Null
    $new = "$path.$([guid]::NewGuid()).tmp"
    [IO.File]::WriteAllText($new, ($settings | ConvertTo-Json))
    [IO.File]::Move($new, $path)
}
Write-Host "Open Herdr to use $core in $Distro."
