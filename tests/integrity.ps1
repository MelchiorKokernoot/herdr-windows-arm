$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$entry = [IO.File]::ReadAllText("$root/install.ps1")
if (!$entry.Contains([IO.File]::ReadAllText("$root/LICENSE"))) { throw 'Embedded license differs' }
foreach ($script in Get-ChildItem "$root/scripts/*.ps1") {
    $digest = (Get-FileHash $script.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    if (!$entry.Contains("'$($script.BaseName)' = '$digest'")) { throw "Update the hash for $script" }
}
