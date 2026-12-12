#requires -Version 5.1
<#
.SYNOPSIS
Installs the RenX Canvas HUD sources into a matching Totem Arts SDK.
.EXAMPLE
.\Install-CanvasHUD.ps1 'C:\Games\SVNRenX' -WhatIf
.EXAMPLE
.\Install-CanvasHUD.ps1 'C:\Games\SVNRenX' -Build
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory, Position=0)]
    [Alias('SdkPath')]
    [string] $Sdk,
    [switch] $Build
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Latin-1 maps every byte to one character. This allows CRLF normalization
# without decoding or re-encoding any of the SDK's non-ASCII characters.
$latin1 = [Text.Encoding]::GetEncoding(28591)
$crlf = "`r`n"
$lf = "`n"

function Get-CanvasFile([string] $Root, [string] $Name) {
    $path = $Root
    foreach ($component in $Name.Split('/')) {
        $path = Join-Path $path $component
        if ((Test-Path -LiteralPath $path) -and
            ([IO.File]::GetAttributes($path) -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Unexpected link at $path"
        }
    }
    if (![IO.Directory]::Exists([IO.Path]::GetDirectoryName($path)) -or [IO.Directory]::Exists($path)) {
        throw "Missing directory or unexpected folder at $path"
    }
    return $path
}

function Read-CanvasFile([string] $Path) {
    if ([IO.File]::Exists($Path)) {
        return $latin1.GetString([IO.File]::ReadAllBytes($Path))
    }
}

function Get-CanvasHash([string] $Content) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $hash = $sha.ComputeHash($latin1.GetBytes($Content.Replace($crlf, $lf)))
        return [BitConverter]::ToString($hash).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Write-CanvasFile($Path, $Expected, $Content) {
    # Stage beside the target. Never replace a file that changed since preflight.
    $temporary = Join-Path ([IO.Path]::GetDirectoryName($Path)) ([IO.Path]::GetRandomFileName())
    $stream = [IO.File]::Open($temporary, [IO.FileMode]::CreateNew)
    try {
        $data = $latin1.GetBytes($Content)
        $stream.Write($data, 0, $data.Length)
        $stream.Dispose()
        if (![object]::Equals((Read-CanvasFile $Path), $Expected)) {
            throw "Changed since preflight: $Path"
        }
        if ($null -eq $Expected) {
            [IO.File]::Move($temporary, $Path)
        } else {
            [IO.File]::Replace($temporary, $Path, [NullString]::Value)
        }
    } finally {
        $stream.Dispose()
        if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
    }
}

$root = (Get-Item -LiteralPath $Sdk).FullName
foreach ($dir in 'Binaries', 'Development', 'UDKGame') {
    if (![IO.Directory]::Exists((Join-Path $root $dir))) {
        throw 'Choose the SDK folder containing Binaries, Development and UDKGame.'
    }
}
$udk = Join-Path $root 'Binaries/Win64/UDK.exe'
if ($Build -and ![IO.File]::Exists($udk)) { throw "Missing Win64 compiler at $udk" }

$manifest = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'tools/canvas-files.json') | ConvertFrom-Json
$plan = [Collections.Generic.List[object]]::new()
$conflicts = [Collections.Generic.List[string]]::new()
$current = 0
foreach ($entry in $manifest.PSObject.Properties) {
    $name = $entry.Name
    if ($name -cnotmatch '^Development/Src/\w+/[Cc]lasses/\w+\.uc$' -and
        $name -cne 'UDKGame/Config/DefaultRenegadeX.ini') {
        throw "Unexpected overlay path $name"
    }
    $source = Get-CanvasFile $PSScriptRoot $name
    $target = Get-CanvasFile $root $name
    $data = $latin1.GetString([IO.File]::ReadAllBytes($source)).Replace($crlf, $lf)
    $old = Read-CanvasFile $target
    if ($null -ne $old -and $data.Equals($old.Replace($crlf, $lf))) {
        ++$current
        continue
    }
    $actual = if ($null -ne $old) { Get-CanvasHash $old }
    if ($actual -cne $entry.Value) {
        $conflicts.Add($name)
        continue
    }
    if ($null -eq $old -or $old.Contains($crlf)) { $data = $data.Replace($lf, $crlf) }
    $plan.Add([pscustomobject]@{ Path=$target; Old=$old; New=$data })
    Write-Verbose $name
}
if ($conflicts.Count) {
    throw ("Missing or modified SDK files. No files changed.`n" + ($conflicts -join "`n"))
}
Write-Output "$($plan.Count) files to apply, $current already current"
if ($plan.Count -and $PSCmdlet.ShouldProcess($root, "Install $($plan.Count) Canvas files")) {
    $written = 0
    try {
        foreach ($step in $plan) {
            Write-CanvasFile $step.Path $step.Old $step.New
            ++$written
        }
    } catch {
        for ($i = $written - 1; $i -ge 0; --$i) {
            $step = $plan[$i]
            try {
                if ($null -ne $step.Old) {
                    Write-CanvasFile $step.Path $step.New $step.Old
                } elseif ($step.New.Equals((Read-CanvasFile $step.Path))) {
                    [IO.File]::Delete($step.Path)
                }
            } catch {
                Write-Warning "Could not roll back $($step.Path). $_"
            }
        }
        throw
    }
    Write-Output "Installed $written SDK files"
} elseif ($plan.Count -and !$WhatIfPreference) {
    return
}

if ($Build -and $PSCmdlet.ShouldProcess($root, 'Rebuild Win64 scripts')) {
    $file = 'CanvasBuild-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '.log'
    $log = Join-Path $root "UDKGame/Logs/$file"
    Write-Output "Building scripts. Log at $log"
    $process = Start-Process -FilePath $udk -WorkingDirectory $root -WindowStyle Hidden `
        -ArgumentList "make -full -unattended -nopause -log=$file" -Wait -PassThru
    if ($process.ExitCode -ne 0 -or !(Select-String -LiteralPath $log -Pattern 'Success - 0 error' -Quiet)) {
        throw "Build failed. Check $log"
    }
    Select-String -LiteralPath $log -Pattern 'Success - 0 error' | ForEach-Object { $_.Line }
}
