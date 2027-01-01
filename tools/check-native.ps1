#Requires -Version 7.2
[CmdletBinding()]
param([string] $Binary, [switch] $Stress)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (!$Binary) {
    $Binary = if ($IsWindows) { "$root/build/bootsift.exe" } else { "$root/build/bootsift" }
}
$Binary = (Resolve-Path -LiteralPath $Binary).Path
$work = Join-Path $root ("build/check-" + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $work)
$script:count = 0
$script:peak = 0
$script:elapsed = 0
$utf8 = [Text.UTF8Encoding]::new($false)
function Invoke-BootSiftCase {
    param([string[]] $Arguments, [int] $Expected, [string] $Output, [string] $Diagnostic)
    $p = [Diagnostics.Process]::new()
    $p.StartInfo.FileName = $Binary
    $p.StartInfo.WorkingDirectory = $work
    $p.StartInfo.UseShellExecute = $false
    $p.StartInfo.RedirectStandardOutput = $true
    $p.StartInfo.RedirectStandardError = $true
    $p.StartInfo.CreateNoWindow = $true
    foreach ($arg in $Arguments) { $p.StartInfo.ArgumentList.Add($arg) }
    try {
        $clock = [Diagnostics.Stopwatch]::StartNew()
        [void]$p.Start()
        $stdout = $p.StandardOutput.ReadToEndAsync()
        $stderr = $p.StandardError.ReadToEndAsync()
        $peak = 0
        while (!$p.WaitForExit(10)) {
            if ($clock.Elapsed.TotalSeconds -gt 15) { $p.Kill($true); throw 'CLI timeout.' }
            $p.Refresh()
            if (!$p.HasExited) { $peak = [math]::Max([long]$peak, [long]$p.PeakWorkingSet64) }
        }
        $clock.Stop()
        $script:elapsed = $clock.ElapsedMilliseconds
        $script:peak = $peak
        $out = $stdout.Result
        $err = $stderr.Result
        $label = "case $($script:count + 1) $($Arguments[0]) $($Arguments[1])"
        if ($p.ExitCode -ne $Expected) { throw "$label returned $($p.ExitCode), expected $Expected." }
        if ($Expected -ge 2) {
            if ($out -or !$err.StartsWith("bootsift: $Diagnostic")) { throw "$label diagnostic mismatch." }
        } elseif ($err -or !$out -or ($Output -and $out -cne "$Output`n")) {
            throw "$label stdout or stderr mismatch."
        }
        if (($out + $err).Contains("TEST_ONLY_901") -or ($out + $err).Contains([char]27)) {
            throw "$label unsafe output."
        }
        $script:count++
    } finally { $p.Dispose() }
}

function Write-CaseText([string]$Name,[string]$Value) {
    [IO.File]::WriteAllText((Join-Path $work $Name),$Value,$utf8)
}

$cases = Get-Content "$root/tests/cases.json" -Raw -Encoding utf8 | ConvertFrom-Json
$policy = "$root/examples/boot.json"
foreach ($case in $cases) {
    $file = Join-Path $root $case.input
    Invoke-BootSiftCase @('analyze',$file,'--format','json') 0 (ConvertTo-Json -InputObject $case.analyze -Compress -Depth 10)
    Invoke-BootSiftCase @('test',$file,'--format','json','--rules',$policy) $case.exit (ConvertTo-Json -InputObject $case.test -Compress -Depth 10)
}
Write-Host "$script:count exact JSON/exit checks passed."
$marker = 'rst:0x1 (POWERON_RESET),boot:0x13 (SPI_FAST_FLASH_BOOT)'
$pass = '{"schema":1,"boot_lines":[1],"restarts":0,"events":[],"violations":[]}'
$unknown = '{"schema":1,"boot_lines":[],"restarts":null,"events":[]}'
Write-CaseText '-log.txt' "$marker`nsensor ready`napp ready"
Write-CaseText 'board λ.txt' "`u{FEFF}$marker`r`n`e[0;32msensor ready`e[0m`r`napp ready"
Invoke-BootSiftCase @('test','--rules',$policy,'--format','json','--','-log.txt') 0 $pass
Invoke-BootSiftCase @('test','board λ.txt','--rules',$policy,'--format','json') 0 $pass
Invoke-BootSiftCase @('analyze',"$root/examples/untrusted.txt") 0
Invoke-BootSiftCase @('analyze','missing-TEST_ONLY_901.txt') 3 '' 'E_IO'
Invoke-BootSiftCase @('analyze','.') 3 '' 'E_'
Invoke-BootSiftCase @('test','x') 2 '' 'E_USAGE'
Invoke-BootSiftCase @('analyze','--bogus','x') 2 '' 'E_USAGE'
Invoke-BootSiftCase @('analyze','x','--format','xml') 2 '' 'E_USAGE'
Invoke-BootSiftCase @('--version') 0
Invoke-BootSiftCase @('--help') 0
foreach ($text in @(''," `t`r`n","TEST_ONLY_901`0", "x`ry", "`e[2J", "`e]8;;url")) {
    Write-CaseText 'malformed.txt' $text
    Invoke-BootSiftCase @('analyze','malformed.txt') 2 '' 'E_'
}
$random = [Random]::new(862)
foreach ($n in 1..24) {
    $data = [byte[]]::new(11 * $n)
    $random.NextBytes($data)
    $data[0] = 255
    [IO.File]::WriteAllBytes("$work/invalid.txt", $data)
    Invoke-BootSiftCase @('analyze','invalid.txt') 2 '' 'E_ENCODING'
}
foreach ($value in @('{}','{','{"version":1,"version":1}','[1]','null','{"TEST_ONLY_901":true}')) {
    Write-CaseText 'rules.json' $value
    Invoke-BootSiftCase @('test','board λ.txt','--rules','rules.json') 2 '' 'E_RULES'
}
$valid = [IO.File]::ReadAllText($policy)
Write-CaseText 'rules.json' $valid.PadRight(16384)
Invoke-BootSiftCase @('test','board λ.txt','--rules','rules.json','--format','json') 0 $pass
Write-CaseText 'rules.json' $valid.PadRight(16385)
Invoke-BootSiftCase @('test','board λ.txt','--rules','rules.json') 3 '' 'E_RULES_READ'
Write-CaseText 'line.txt' (('x'*16384)+"`r`n")
Invoke-BootSiftCase @('analyze','line.txt','--format','json') 0 $unknown
Write-CaseText 'line.txt' ('x'*16385)
Invoke-BootSiftCase @('analyze','line.txt') 3 '' 'E_LINE_LIMIT'
if ($Stress) {
    foreach ($entry in @( @("$marker`n",10001,'E_MARKER_LIMIT'), @("Brownout detector was triggered`n",10000,'E_EVENT_LIMIT') )) {
        Write-CaseText 'dense.txt' ($entry[0] * $entry[1])
        Invoke-BootSiftCase @('analyze','dense.txt','--format','json') 0
        Write-CaseText 'dense.txt' ($entry[0] * ($entry[1]+1))
        Invoke-BootSiftCase @('analyze','dense.txt','--format','json') 3 '' $entry[2]
    }
    $row = ('s' * 127) + "`n"
    Write-CaseText 'boundary.txt' ($row * 262144)
    Invoke-BootSiftCase @('analyze','boundary.txt','--format','json') 0 $unknown
    [IO.File]::AppendAllText("$work/boundary.txt",'x',$utf8)
    Invoke-BootSiftCase @('analyze','boundary.txt') 3 '' 'E_SIZE_LIMIT'
    Write-CaseText 'bench.txt' ($row * 81920)
    $times = @()
    $highest = 0
    foreach ($n in 0..10) {
        Invoke-BootSiftCase @('analyze','bench.txt','--format','json') 0 $unknown
        if ($n -gt 0) {
            $times += $script:elapsed
            $highest = [math]::Max([long]$highest,[long]$script:peak)
        }
    }
    $times = $times | Sort-Object
    $median = ($times[4]+$times[5])/2
    Write-Host "10 MiB, ten runs: median $median ms, slowest $($times[9]) ms, sampled peak $highest bytes."
}
Write-Host "$script:count native invocations passed."
