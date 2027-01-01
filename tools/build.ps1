#Requires -Version 7.2
# Run in a separate pwsh process. No user PATH edits or automatic downloads.
[CmdletBinding(DefaultParameterSetName='Installed')]
param(
    [Parameter(ParameterSetName='Installed')][string] $Compiler = 'blood',
    [Parameter(ParameterSetName='Archive',Mandatory)][string] $Archive,
    [switch] $Preflight, [switch] $Probe, [switch] $Stress
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = Split-Path -Parent $PSScriptRoot
$version = '0.0.30'
if ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture -ne 'X64' -or
    !($IsLinux -or $IsWindows)) { throw 'This build targets Windows or Linux x64.' }
$platform = if ($IsWindows) { 'windows' } else { 'linux' }
$suffix = if ($IsWindows) { '.exe' } else { '' }
$sha = if ($IsWindows) {
    'cd2afe5aeeb4a63d72cf7800b27bb349a99b069ddbae7592852778dbf9fddbec'
} else {
    '634709a5df3dcea0b6922ad6d48c426cfe92987f1457c4a13e678ab4915cf1ab'
}
if ($Archive) {
    $Archive = (Resolve-Path -LiteralPath $Archive).Path
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $Archive).Hash -ne $sha) {
        throw "SHA256 mismatch for Blood $version ($platform x64). No files extracted."
    }
}
if ($IsWindows -and (Test-Path "$env:ProgramFiles\LLVM\bin\clang.exe")) {
    $env:PATH = "$env:ProgramFiles\LLVM\bin;$env:PATH"
}
if ($IsWindows) {
    # Local fallback for Windows hosts with the Android NDK and Rust's LLD.
    $ndkClang = Join-Path $HOME 'AppData\Local\Android\Sdk\ndk\28.2.13676358\toolchains\llvm\prebuilt\windows-x86_64\bin\clang.exe'
    $rustLLD = Join-Path $HOME '.rustup\toolchains\stable-x86_64-pc-windows-msvc\lib\rustlib\x86_64-pc-windows-msvc\bin\gcc-ld\lld-link.exe'
    if (!$env:BLOOD_CC -and !(Get-Command clang.exe -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $ndkClang)) {
        $env:BLOOD_CC = $ndkClang
    }
    if (!(Get-Command lld-link.exe -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $rustLLD)) {
        $env:PATH = "$(Split-Path -Parent $rustLLD);$env:PATH"
    }
}
$cc = if ($env:BLOOD_CC) { $env:BLOOD_CC } else { 'clang' }
$clangInfo = & $cc --version
if ($LASTEXITCODE -ne 0 -or $clangInfo[0] -notmatch 'clang version (\d+)' -or
    [int] $Matches[1] -lt 16) { throw 'Clang 16 or newer required.' }
Write-Host $clangInfo[0]
if ($IsWindows) {
    & lld-link.exe --version
    if ($LASTEXITCODE -ne 0) { throw 'lld-link is unavailable.' }
}
if ($Preflight) {
    Write-Host "Host tool check passed on $platform x64. Blood has not run."
    return
}

$work = Join-Path $root ("build/native-" + [guid]::NewGuid().ToString('N'))
if (!$Archive) {
    $Compiler = (Get-Command -Name $Compiler -CommandType Application).Source
}
$source = New-Item -ItemType Directory -Path "$work/source" -Force
$smoke = New-Item -ItemType Directory -Path "$work/run" -Force
if ($Archive) {
    $install = New-Item -ItemType Directory -Path "$work/toolchain"
    & tar -xf $Archive -C $install.FullName
    if ($LASTEXITCODE -ne 0) { throw 'Cannot extract the verified compiler archive.' }
    $candidates = @(Get-ChildItem -LiteralPath $install.FullName -Recurse -File -Filter "blood$suffix")
    if ($candidates.Count -ne 1) { throw 'Expected exactly one compiler in the archive.' }
    $Compiler = $candidates[0].FullName
}
$env:BLOOD_TOOLCHAIN = 'local'
$env:BLOOD_OFFLINE = '1'
$env:BLOOD_DB = $null
$cacheBase = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { Split-Path -Parent $root }
$env:BLOOD_CACHE_DIR = (New-Item -ItemType Directory -Path (Join-Path $cacheBase '.bootsift-cache') -Force).FullName
$env:TEMP = (New-Item -ItemType Directory -Path "$work/tmp").FullName
$env:TMP = $env:TEMP
if ($Archive) { Remove-Item Env:BLOOD_STD_STORE -ErrorAction SilentlyContinue }
$banner = & $Compiler --version
if ($LASTEXITCODE -ne 0 -or "$banner" -notmatch '\b0\.0\.30\b') { throw "Expected Blood $version." }
Write-Host "$banner on $platform x64"
$package = if ($Probe) { "$PSScriptRoot/probe" } else { $root }
$name = if ($Probe) { 'bootsift-probe' } else { 'bootsift' }
Copy-Item -LiteralPath "$package/package.blood","$package/src" -Destination $source.FullName -Recurse
$binary = Join-Path $smoke.FullName "$name$suffix"
$env:BLOOD_CPU = 'generic'
Push-Location $source.FullName
try {
    foreach ($command in 'check','lint','test') {
        & $Compiler $command
        if ($LASTEXITCODE -ne 0) { throw "blood $command failed." }
    }
    & $Compiler build bootsift.main --release -o $binary
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $binary -PathType Leaf)) {
        throw 'Native build failed.'
    }
} finally { Pop-Location }

if (!$Probe) {
    & "$PSScriptRoot/check-native.ps1" -Binary $binary -Stress:$Stress
    $target = Join-Path $root "build/$name$suffix"
    Copy-Item -LiteralPath $binary -Destination $target -Force
    Write-Host "Verified CLI at $target"
    return
}
function Assert-ProbeResult {
    param([string]$Capture, [string]$Config, [int]$ExitCode, [string]$Expected)
    $output = & $binary $Capture $Config 2>stderr.txt
    $code = $LASTEXITCODE
    $err = (Get-Content -LiteralPath stderr.txt -Raw) -as [string]
    if ($code -ne $ExitCode) { throw "Unexpected exit $code for $Capture ($Config)." }
    if ($code -ge 2) {
        if ($output -or $err.Trim() -cne $Expected) { throw "Wrong diagnostic for $Capture ($Config)." }
    } else {
        if ($err -or @($output).Count -ne 1 -or "$output" -cne $Expected) {
            throw "Wrong report for $Capture."
        }
    }
}
Push-Location $smoke.FullName
try {
    Copy-Item -LiteralPath "$root/tests/probe.json" -Destination 'config.json'
    foreach ($file in 'healthy','brownout','partial') {
        Copy-Item -LiteralPath "$root/examples/$file.txt" -Destination .
    }
    Set-Content -LiteralPath 'dup.json' -Value '{"version":1,"version":1}' -NoNewline
    Set-Content -LiteralPath 'unknown.json' -Value '{"version":1,"extra":1}' -NoNewline
    Set-Content -LiteralPath 'large.txt' -Value ('A' * 16385) -NoNewline
    Set-Content -LiteralPath 'limit.txt' -Value ('A' * 16384) -NoNewline
    Set-Content -LiteralPath 'bad.txt' -Value ([byte[]]@(255)) -AsByteStream
    Assert-ProbeResult healthy.txt config.json 0 '{"boot_lines":[1],"restarts":0}'
    Assert-ProbeResult brownout.txt config.json 0 '{"boot_lines":[1,4],"restarts":1}'
    Assert-ProbeResult partial.txt config.json 1 '{"boot_lines":[],"restarts":null}'
    Assert-ProbeResult limit.txt config.json 1 '{"boot_lines":[],"restarts":null}'
    Assert-ProbeResult healthy.txt dup.json 2 E_CONFIG_JSON
    Assert-ProbeResult healthy.txt unknown.json 2 E_CONFIG_JSON
    Assert-ProbeResult bad.txt config.json 2 E_CAPTURE_UTF8
    Assert-ProbeResult large.txt config.json 3 E_CAPTURE_READ
    Assert-ProbeResult absent.txt config.json 3 E_CAPTURE_READ
    Write-Host "Nine native smoke checks passed. Probe at $binary"
} finally { Pop-Location }
