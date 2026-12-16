# Windows SteamPipe staging from a previously tested playtest. No Steam client,
# login, release branch, export, execution of the binary or network requests.
[CmdletBinding(DefaultParameterSetName='Preview')]
param(
    [Parameter(Mandatory, ParameterSetName='Lint')][switch]$CheckOnly,
    [Parameter(Mandatory, ParameterSetName='Preview')][ValidateRange(1,4294967295)][long]$AppId,
    [Parameter(Mandatory, ParameterSetName='Preview')][ValidateRange(1,4294967295)][long]$DepotId,
    [Parameter(Mandatory, ParameterSetName='Preview')][string]$InputFolder,
    [Parameter(Mandatory, ParameterSetName='Preview')][string]$Destination
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$files = [ordered]@{
    'Игра.exe' = 'WWIIHorror.exe'
    'Игра.pck' = 'WWIIHorror.pck'
    'Лицензия Godot.txt' = 'GODOT-LICENSE.txt'
}

function New-PreviewManifest([long]$Game, [long]$WindowsDepot) {
    if ($Game -le 0 -or $WindowsDepot -le 0 -or $Game -eq $WindowsDepot) {
        throw 'Supply distinct positive Steam AppID and Windows DepotID values.'
    }
    $rows = foreach ($name in $files.Values) {
        '            "FileMapping"'
        '            {'
        '                "LocalPath" "' + $name + '"'
        '                "DepotPath" "."'
        '                "Recursive" "0"'
        '            }'
    }
    @"
"AppBuild"
{
    "AppID" "$Game"
    "Desc" "Windows x64 review"
    "Preview" "1"
    "ContentRoot" "..\content"
    "BuildOutput" "..\output"
    "Depots"
    {
        "$WindowsDepot"
        {
$($rows -join [Environment]::NewLine)
        }
    }
}
"@
}

function Assert-PreviewManifest([string]$Manifest) {
    if ($Manifest -notmatch '"Preview"\s+"1"' -or $Manifest -match 'SetLive|SteamPassword|\*|override\.cfg|steam_appid\.txt') {
        throw 'The preview must never upload content, publish or map a wildcard.'
    }
    if ([regex]::Matches($Manifest, '"FileMapping"').Count -ne $files.Count) { throw 'Unexpected depot file count.' }
    foreach ($name in $files.Values) {
        if (-not $Manifest.Contains('"LocalPath" "' + $name + '"')) { throw "Missing $name." }
    }
}

if ($CheckOnly) {
    # Text in memory only. Do not copy, export or upload anything.
    $sample = New-PreviewManifest 1000 1001
    Assert-PreviewManifest $sample
    foreach ($test in @('SetLive', '*', 'override.cfg', 'steam_appid.txt')) {
        $blocked = $false
        try { Assert-PreviewManifest ($sample + $test) } catch { $blocked = $true }
        if (-not $blocked) { throw "Guard failed for $test." }
    }
    $blocked = $false
    try { Assert-PreviewManifest ($sample.Replace('"Preview" "1"', '"Preview" "0"')) } catch { $blocked = $true }
    if (-not $blocked) { throw 'A live upload was allowed.' }
    Write-Output 'SteamPipe preview validation passed in memory. No staging, packaging or upload.'
    return
}

$manifest = New-PreviewManifest $AppId $DepotId
Assert-PreviewManifest $manifest
$source = (Resolve-Path -LiteralPath $InputFolder).ProviderPath
if (Test-Path -LiteralPath $Destination) { throw 'Destination must be new.' }
$record = Get-Content -LiteralPath (Join-Path $source 'ВЕРСИЯ.txt') -Raw -Encoding utf8
$hashes = @{}
foreach ($name in $files.Keys) {
    $from = Join-Path $source $name
    $info = Get-Item -LiteralPath $from
    if ($info.PSIsContainer -or $info.Length -lt 1 -or ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a non-empty local file: $name"
    }
    $hashes[$name] = (Get-FileHash -LiteralPath $from -Algorithm SHA256).Hash
    if ($name -match '\.(exe|pck)$') {
        $pattern = [regex]::Escape($name) + ':[^\r\n]*SHA-256\s+' + $hashes[$name] + '\b'
        if ($record -notmatch $pattern) { throw "Version record mismatch for $name." }
    }
}
$signature = Get-AuthenticodeSignature -LiteralPath (Join-Path $source 'Игра.exe')
if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.GetNameInfo('SimpleName', $false) -ne 'Prehensile Tales B.V.') {
    throw 'Expected a signed Godot executable.'
}
$root = (New-Item -ItemType Directory -Path $Destination).FullName
$content = (New-Item -ItemType Directory -Path (Join-Path $root 'content')).FullName
$scripts = (New-Item -ItemType Directory -Path (Join-Path $root 'scripts')).FullName
$null = New-Item -ItemType Directory -Path (Join-Path $root 'output')
foreach ($name in $files.Keys) {
    $to = Join-Path $content $files[$name]
    Copy-Item -LiteralPath (Join-Path $source $name) -Destination $to
    if ((Get-FileHash -LiteralPath $to -Algorithm SHA256).Hash -ne $hashes[$name]) {
        throw "Copy failed for $name. No manifest was written."
    }
}
$path = Join-Path $scripts "app_build_$AppId.vdf"
[IO.File]::WriteAllText($path, $manifest, [Text.UTF8Encoding]::new($false))
Write-Output "SteamPipe preview only: $path"
