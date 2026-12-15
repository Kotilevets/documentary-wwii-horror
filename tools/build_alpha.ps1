# Windows release rehearsal for the playtest. Run from a fresh checkout with Python 3.
# No uploads, signing keys, Steam account or editor window required.
[CmdletBinding()]
param([string]$Godot = "")
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Get-Item -LiteralPath $PSScriptRoot).Parent.FullName
$day = Get-Date -Format 'yyyy-MM-dd'
$build = Join-Path $root 'build'
$folder = Join-Path $build "wwii-horror-playtest-$day"
$exe = 'Godot_v4.7.2-stable_win64.exe'
$python = (Get-Command python -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source

function Assert-AlphaEngine([string]$Path) {
    $signature = Get-AuthenticodeSignature -FilePath ([System.Management.Automation.WildcardPattern]::Escape($Path))
    if ($signature.Status -ne 'Valid' -or
        $signature.SignerCertificate.GetNameInfo('SimpleName', $false) -ne 'Prehensile Tales B.V.' -or
        (Get-Item -LiteralPath $Path).VersionInfo.FileVersion -ne '4.7.2') {
        throw 'Expected the signed, official Godot 4.7.2 Windows engine.'
    }
}

function Invoke-AlphaEngine([string]$Binary, [string[]]$Options, [string]$Label) {
    $log = Join-Path $scratch "$Label.log"
    $arguments = @('--headless', '--log-file', ('"' + $log + '"')) + $Options
    $process = Start-Process -FilePath $Binary -ArgumentList $arguments -WindowStyle Hidden -PassThru -Wait -WorkingDirectory $root
    if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $log) -or
        (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|^ERROR:|Parse Error:|Compile Error:' -Quiet)) {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 60 }
        throw "Godot $Label failed. See $log"
    }
}

# Keep the existing playtest and files from interrupted builds intact.
foreach ($suffix in @('', '.new', '.zip', '.zip.tmp', '-mac.zip', '-linux.tar.gz', '-linux.tar.gz.tmp', '-mac.zip.tmp')) {
    if (Test-Path -LiteralPath ($folder + $suffix)) { throw "Use a fresh checkout. A build for $day already exists." }
}
$pack = Join-Path $build 'windows\game.pck'
if (Test-Path -LiteralPath $pack) { throw 'Use a fresh checkout. build/windows/game.pck already exists.' }
$scratch = Join-Path $build ('verify-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $scratch | Out-Null
New-Item -ItemType Directory -Path (Split-Path -Parent $pack) -Force | Out-Null
if (-not $Godot) {
    $engineZip = Join-Path $scratch 'engine.zip'
    $url = 'https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_win64.exe.zip'
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $engineZip
    Expand-Archive -LiteralPath $engineZip -DestinationPath $scratch
    $Godot = Join-Path $scratch $exe
} else {
    $Godot = (Resolve-Path -LiteralPath $Godot).Path
}
if ((Split-Path -Leaf $Godot) -ne $exe) { throw "Pass $exe, not a console wrapper." }
Assert-AlphaEngine $Godot
$console = Join-Path (Split-Path -Parent $Godot) 'Godot_v4.7.2-stable_win64_console.exe'
if (Test-Path -LiteralPath $console) { Assert-AlphaEngine $console }
$oldData = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
$oldUtf = $env:PYTHONUTF8
try {
    $env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $scratch 'profile')).FullName
    $env:LOCALAPPDATA = (New-Item -ItemType Directory -Path (Join-Path $scratch 'local')).FullName
    $env:PYTHONUTF8 = '1'
    Invoke-AlphaEngine $Godot @('--path', '.', '--import') 'import'
    Invoke-AlphaEngine $Godot @('--path', '.', '--export-pack', '"Windows Desktop"', 'build/windows/game.pck') 'export'
    & $python -I (Join-Path $PSScriptRoot 'check_pck.py') $pack
    if ($LASTEXITCODE -ne 0) { throw 'Invalid PCK contents.' }
    # Signing tools need the normal Windows module and trust store paths.
    $env:APPDATA = $oldData
    $env:LOCALAPPDATA = $oldLocal
    & $python -I (Join-Path $PSScriptRoot 'make_playtest_build.py') --godot $Godot --date $day --no-linux --no-mac
    if ($LASTEXITCODE -ne 0) { throw 'Packaging failed.' }
    $binary = Get-ChildItem -LiteralPath $folder -Filter '*.exe' -File | Select-Object -First 1
    $data = Get-ChildItem -LiteralPath $folder -Filter '*.pck' -File | Select-Object -First 1
    if ($binary.BaseName -ne $data.BaseName -or (Get-FileHash -LiteralPath $pack).Hash -ne (Get-FileHash -LiteralPath $data.FullName).Hash) {
        throw 'The packaged data does not match the export.'
    }
    Assert-AlphaEngine $binary.FullName
    $env:APPDATA = Join-Path $scratch 'profile'
    $env:LOCALAPPDATA = Join-Path $scratch 'local'
    Invoke-AlphaEngine $binary.FullName @('--main-pack', ('"' + $data.FullName + '"'), '--quit-after', '45') 'menu'
    Get-FileHash -Algorithm SHA256 -LiteralPath ($folder + '.zip') | Format-List
} finally {
    $env:APPDATA = $oldData
    $env:LOCALAPPDATA = $oldLocal
    $env:PYTHONUTF8 = $oldUtf
}
