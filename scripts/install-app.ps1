# SPDX-License-Identifier: Apache-2.0
# Adapted from herdrdev/herdr-app (Apache-2.0). Support Windows 11 ARM64 via x64 emulation.
# Core installation adapted from herdrdev/herdr-core (Apache-2.0). Verify pinned archives locally.
# The app into %LOCALAPPDATA%\Programs\herdr-app (added to your PATH for
# `herdr-app`), Herdr in the Start menu. The core is installed
# only if none is there yet; the app keeps it current after that. Running it
# again updates the app (an open one keeps running until it quits). No admin
# needed. HERDR_RELEASES_URL points elsewhere (tests).

# Its own scope: under `irm | iex` it would otherwise set the caller's variables.
& {
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

# throw, not exit: under `irm | iex`, exit would close the person's window.
function Fail($why) { throw "herdr: $why" }

$releases = if ($env:HERDR_RELEASES_URL) { $env:HERDR_RELEASES_URL.TrimEnd("/") } else { "https://releases.herdr.dev" }
$dir = Join-Path $env:LOCALAPPDATA "Programs\herdr-app"
$arch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
if ($arch -eq "ARM64") {
    if ([Environment]::OSVersion.Version.Build -lt 22000) { Fail "x64 emulation requires Windows 11 on ARM" }
    Write-Host "Windows ARM64 detected. Using Windows 11 x64 emulation."
} elseif ($arch -ne "AMD64") {
    Fail "no build for $arch Windows yet"
}
$version = "0.1.21"
# Windows' own tar: Git Bash's, often first on PATH, takes C:\ for a remote host.
$tar = Join-Path $env:SystemRoot "System32\tar.exe"
if (-not (Get-Command curl.exe -ErrorAction SilentlyContinue) -or -not (Test-Path $tar)) {
    Fail "needs curl.exe and tar.exe (Windows 10 1803 or newer)"
}

function Get-Archive($url, $destination, $expected) {
    curl.exe --proto '=https' -fsSL $url -o $destination
    if ($LASTEXITCODE) { Fail "download failed: $url" }
    $stream = [IO.File]::OpenRead($destination)
    try { $got = -join ([Security.Cryptography.SHA256]::Create().ComputeHash($stream) | ForEach-Object { $_.ToString("x2") }) } finally { $stream.Close() }
    if ($got -ne $expected) { Fail "checksum mismatch: $url" }
}

$tmp = Join-Path ([IO.Path]::GetTempPath()) "herdr-install-$([guid]::NewGuid())"
New-Item -ItemType Directory $tmp | Out-Null
try {
    Write-Host "Installing Herdr $version for windows-x86_64..."
    Get-Archive "$releases/app/$version/herdr-app-windows-x86_64.tar.gz" "$tmp\app.tar.gz" 'f3aa46d831b820315c5df0a07be39cbe7e88adbc0c5fbd648ab3c357806621f1'
    & $tar -xzf "$tmp\app.tar.gz" -C $tmp
    if ($LASTEXITCODE -or -not (Test-Path "$tmp\herdr-app\herdr-app.exe")) { Fail "the download holds no complete app" }

    if ($arch -eq "ARM64") {
        $probe = Start-Process -FilePath "$tmp\herdr-app\herdr-app.exe" -ArgumentList "--version" -Wait -PassThru
        if ($probe.ExitCode -ne 0) { Fail "the x64 app failed to start under emulation" }
    }

    # A running app's folder can be renamed, not deleted: the old one goes
    # now if it can, else on the next install.
    New-Item -ItemType Directory -Force (Split-Path $dir) | Out-Null
    Remove-Item -Recurse -Force "$dir.old" -ErrorAction SilentlyContinue
    if (Test-Path $dir) { Rename-Item $dir "$dir.old" }
    try {
        Move-Item "$tmp\herdr-app" $dir
    } catch {
        if ((Test-Path "$dir.old") -and !(Test-Path $dir)) { Rename-Item "$dir.old" $dir }
        throw
    }
    Remove-Item -Recurse -Force "$dir.old" -ErrorAction SilentlyContinue

    $exe = Join-Path $dir "herdr-app.exe"
    $menu = Join-Path ([Environment]::GetFolderPath("Programs")) "Herdr.lnk"
    $link = (New-Object -ComObject WScript.Shell).CreateShortcut($menu)
    $link.TargetPath = $exe
    $link.WorkingDirectory = $env:USERPROFILE
    $link.Description = "Terminals and coding agents that keep running"
    $link.Save()

    # Older archives from release mirrors may not include an uninstaller.
    $uninstaller = Join-Path $dir "uninstall.ps1"
    if (Test-Path -LiteralPath $uninstaller) {
        $powershell = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
        & $powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $uninstaller -RegisterVersion $version
        if ($LASTEXITCODE) {
            Write-Warning "Herdr was installed, but its Installed Apps entry could not be registered (exit $LASTEXITCODE)."
        }
    }

    $dirs = @($dir)
    $coreDir = Join-Path $env:LOCALAPPDATA "Programs\herdr-core"
    $core = Join-Path $coreDir "herdr-core.exe"
    if (!(Test-Path $core)) {
        $other = Get-Command herdr-core.exe -CommandType Application -ErrorAction SilentlyContinue
        if ($other) {
            $core = $other.Source
        } else {
            Get-Archive "$releases/core/0.1.23/herdr-core-windows-x86_64.zip" "$tmp\core.zip" '453e31fdb4827b087ae0e8e596e73882fe66be0d6c9e9d27afe4a90f8b31d723'
            New-Item -ItemType Directory "$tmp\core" | Out-Null
            & $tar -xf "$tmp\core.zip" -C "$tmp\core"
            if ($LASTEXITCODE -or !(Test-Path "$tmp\core\conpty\conpty.dll")) { Fail "incomplete core archive" }
            & "$tmp\core\herdr-core.exe" --version
            if ($LASTEXITCODE) { Fail "downloaded core failed to start" }
            if (Test-Path $coreDir) { Fail "inspect incomplete installation at $coreDir before retrying" }
            Move-Item "$tmp\core" $coreDir
            if (!(Get-Command hc -ErrorAction SilentlyContinue) -and !(Test-Path "$coreDir\hc.exe")) {
                New-Item -ItemType HardLink -Path "$coreDir\hc.exe" -Target $core | Out-Null
            }
        }
    }
    & $core --version
    if ($LASTEXITCODE) { Fail "herdr-core failed to start" }
    if ($core -eq "$coreDir\herdr-core.exe") { $dirs += $coreDir }

    foreach ($dir in $dirs) {
        # The raw user PATH, so %VARIABLES% in it stay unexpanded and keep their type.
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey("Environment", $true)
        $raw = [string]$key.GetValue("Path", "", [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $listed = $raw -split ";" | Where-Object { $_.Trim().TrimEnd("\") -ieq $dir.TrimEnd("\") }
        if (-not $listed) {
            $kind = if ($key.GetValueNames() -contains "Path") { $key.GetValueKind("Path") } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
            $key.SetValue("Path", $(if ($raw) { "$($raw.TrimEnd(';'));$dir" } else { $dir }), $kind)
            # Setting any user variable tells running programs the environment changed.
            [Environment]::SetEnvironmentVariable("HERDR_INSTALLING", "1", "User")
            [Environment]::SetEnvironmentVariable("HERDR_INSTALLING", $null, "User")
        }
        $key.Close()
        if (($env:Path -split ";") -notcontains $dir) { $env:Path += ";$dir" }
    }

    Write-Host "Herdr is installed. Open it from the Start menu, or run: herdr-app"
} finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
}
