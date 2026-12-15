# The hosted runner need not have an Ubuntu distribution.
$ErrorActionPreference = 'Stop'
$root = Join-Path $env:RUNNER_TEMP "settings-$([guid]::NewGuid())"
$env:HERDR_APP_HOME = $root
$setup = "$PSScriptRoot\..\scripts\setup-wsl.ps1"
$path = Join-Path $root 'settings.json'
$state = @{ installed = $false; fail = $false }

function wsl.exe {
    $global:LASTEXITCODE = 0
    if ($args -contains 'printenv') { return '/home/test' }
    if ($args -contains 'test' -and !$state.installed) { $global:LASTEXITCODE = 1 }
    if ($args -contains 'bash') { $state.installed = $true }
}

function Start-Process {
    param($RedirectStandardOutput, $RedirectStandardError)
    $probe = Get-Content "$env:HERDR_APP_HOME\settings.json" -Raw | ConvertFrom-Json
    if ($probe.core -ne '/home/test/.local/bin/herdr-core') { throw 'Wrong probe path' }
    Set-Content $RedirectStandardOutput 'probe'
    Set-Content $RedirectStandardError ''
    $process = [pscustomobject]@{ Handle = 1; ExitCode = [int]$state.fail }
    $process | Add-Member ScriptMethod WaitForExit { $true }
    $process | Add-Member ScriptMethod Dispose {}
    return $process
}

try {
    & $setup -Distro Ubuntu
    if (!$state.installed -or !(Test-Path $path)) { throw 'First setup failed' }
    $before = '{"zoom":2,"sounds":{"enabled":false},"wsl":"Old"}'
    [IO.File]::WriteAllText($path, $before)
    $state.fail = $true
    try { & $setup -Distro Ubuntu; throw 'Accepted failed probe' }
    catch { if ($_ -notlike '*Core check failed*') { throw } }
    if ([IO.File]::ReadAllText($path) -cne $before) { throw 'Settings changed on failure' }
    $state.fail = $false
    & $setup -Distro Ubuntu
    & $setup -Distro Ubuntu
    $saved = Get-Content $path -Raw | ConvertFrom-Json
    if ($saved.wsl -ne 'Ubuntu' -or $saved.core -ne '/home/test/.local/bin/herdr-core' -or
        $saved.zoom -ne 2 -or $saved.sounds.enabled -ne $false) { throw 'Settings not preserved' }
    $backups = @(Get-ChildItem "$root\*.bak")
    if ($backups.Count -ne 1 -or [IO.File]::ReadAllText($backups[0].FullName) -cne $before) {
        throw 'Expected one backup of the original settings'
    }
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
