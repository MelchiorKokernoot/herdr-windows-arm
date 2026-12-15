param([ValidateNotNullOrEmpty()][string]$Distro)

& {
    $ErrorActionPreference = 'Stop'
    if ($env:OS -ne 'Windows_NT' -or [Environment]::OSVersion.Version.Build -lt 22000) {
        throw 'Run this installer in Windows 11 PowerShell.'
    }

    $base = 'https://raw.githubusercontent.com/MelchiorKokernoot/herdr-windows-arm/refs/tags/v1.0.0/scripts'
    foreach ($name in 'install-cli', 'install-app', 'setup-wsl') {
        if ($name -eq 'setup-wsl' -and !$Distro) { continue }
        $params = @{}
        if ($name -eq 'setup-wsl') { $params.Distro = $Distro }
        if ($PSScriptRoot) {
            & "$PSScriptRoot\scripts\$name.ps1" @params
        } else {
            & ([scriptblock]::Create((Invoke-RestMethod "$base/$name.ps1"))) @params
        }
    }
}
