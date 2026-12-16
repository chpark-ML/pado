# Windows PowerShell 5.1 or newer. Run as the current user.
& {
    $ErrorActionPreference = 'Stop'
    if (-not [Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Major -lt 10) {
        throw 'Pado requires 64-bit Windows 10 or newer.'
    }
    $url = 'https://github.com/chpark-ML/pado/releases/download/v1.3.0/Pado-Windows-x64.zip'
    $digest = 'd27bb4acdac7b159d61b745073ea889360370bce13c34eb0d54c8a907c671889'
    $root = Join-Path $env:LOCALAPPDATA 'Programs'
    $app = Join-Path $root 'Pado'
    $exe = Join-Path $app 'Pado.exe'
    $marker = Join-Path $app '.pado-install'
    if ((Test-Path -LiteralPath $app) -and !(Test-Path -LiteralPath $marker -PathType Leaf)) {
        throw "Not replacing an unmanaged folder at $app"
    }
    if (Get-Process -Name Pado -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }) {
        throw 'Quit Pado from its tray menu before updating.'
    }
    $tmp = Join-Path $root ('.Pado-' + [Guid]::NewGuid().ToString('N'))
    $old = Join-Path $tmp 'old'
    $zip = Join-Path $tmp 'Pado.zip'
    $new = Join-Path $tmp 'unpacked'
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
        & curl.exe -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 12 --max-time 90 --retry 2 $url -o $zip
        if ($LASTEXITCODE -ne 0 -or (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $digest) {
            throw 'Pado download or checksum failed.'
        }
        Expand-Archive -LiteralPath $zip -DestinationPath $new
        if (!(Test-Path -LiteralPath (Join-Path $new 'Pado.exe') -PathType Leaf)) { throw 'Missing Pado.exe' }
        Set-Content -LiteralPath (Join-Path $new '.pado-install') -Value '1.3.0'
        if (Test-Path -LiteralPath $app) { Move-Item -LiteralPath $app -Destination $old }
        try { Move-Item -LiteralPath $new -Destination $app }
        catch {
            if (Test-Path -LiteralPath $old) { Move-Item -LiteralPath $old -Destination $app }
            throw
        }
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
        $link = Join-Path ([Environment]::GetFolderPath('Programs')) 'Pado.lnk'
        $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
        $shortcut.TargetPath = $exe
        $shortcut.WorkingDirectory = $app
        $shortcut.Save()
        Write-Output "Installed Pado 1.3.0 at $app"
        if ($env:PADO_NO_LAUNCH -ne '1') { Start-Process -FilePath $exe }
    } finally {
        if (!(Test-Path -LiteralPath $old)) { Remove-Item -LiteralPath $tmp -Force -Recurse }
    }
}
