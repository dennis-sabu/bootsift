#Requires -Version 7.2
[CmdletBinding(DefaultParameterSetName='Installed')]
param(
    [Parameter(ParameterSetName='Installed')][string] $Compiler = 'blood',
    [Parameter(ParameterSetName='Archive',Mandatory)][string] $Archive
)
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'Windows x64 required.' }
$root = Split-Path -Parent $PSScriptRoot
& "$PSScriptRoot/build.ps1" @PSBoundParameters -Stress
$exe = "$root/build/bootsift.exe"
$version = & $exe --version
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^bootsift ([0-9a-z.-]+)$') { throw 'Invalid CLI version.' }
$name = "bootsift-$($Matches[1])-windows-x64"
$work = "$root/build/package-$([guid]::NewGuid().ToString('N'))"
$stage = New-Item -ItemType Directory -Path "$work/$name/examples" -Force
Copy-Item -LiteralPath $exe,"$root/LICENSE","$root/README.md" -Destination "$work/$name"
Copy-Item -LiteralPath "$root/third-party" -Destination "$work/$name" -Recurse
foreach ($file in 'boot.json','healthy.txt','brownout.txt') {
    Copy-Item -LiteralPath "$root/examples/$file" -Destination $stage.FullName
}
$zip = "$work/$name.zip"
Compress-Archive -LiteralPath "$work/$name" -DestinationPath $zip
Expand-Archive -LiteralPath $zip -DestinationPath "$work/unpacked"
Push-Location "$work/unpacked/$name"
try {
    $env:PATH = "$env:SystemRoot\System32;$env:SystemRoot"
    foreach ($sample in 'healthy','brownout') {
        $expected = if ($sample -eq 'healthy') { 0 } else { 1 }
        $report = & .\bootsift.exe test "examples/$sample.txt" --rules examples/boot.json --format json
        if ($LASTEXITCODE -ne $expected) { throw "Unexpected result for $sample." }
        $case = Get-Content "$root/tests/cases.json" -Raw | ConvertFrom-Json | Where-Object name -eq $sample
        if ($report -cne ($case.test | ConvertTo-Json -Compress -Depth 10)) { throw "Report mismatch for $sample." }
    }
} finally { Pop-Location }
$dist = New-Item -ItemType Directory -Path "$root/dist" -Force
Copy-Item -LiteralPath $zip -Destination $dist.FullName -Force
$hash = (Get-FileHash "$root/dist/$name.zip" -Algorithm SHA256).Hash.ToLowerInvariant()
Set-Content "$root/dist/$name.zip.sha256" "$hash  $name.zip" -Encoding ascii
Write-Host "Verified archive at $root/dist/$name.zip"
