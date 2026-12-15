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
    wsl.exe -d $Distro --cd '~' -e bash -c 'set -e; installer=$(curl -fsSL https://releases.herdr.dev/core/install.sh); sh <<< $installer'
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
