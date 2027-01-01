# BootSift

[![Native checks](https://github.com/dennis-sabu/bootsift/actions/workflows/phase0.yml/badge.svg)](https://github.com/dennis-sabu/bootsift/actions/workflows/phase0.yml)
[![Fixture contract](https://github.com/dennis-sabu/bootsift/actions/workflows/contract.yml/badge.svg)](https://github.com/dennis-sabu/bootsift/actions/workflows/contract.yml)
[MIT license](https://github.com/dennis-sabu/bootsift/blob/main/LICENSE)

BootSift checks **every boot** in a saved classic ESP32 serial log. Run it offline from your terminal or use its exit code in CI. Written in [Blood](https://github.com/anomalyco/blood), currently in experimental alpha.

A board can print `app ready` after an earlier startup failed. Here’s what BootSift finds in the [six-line example](https://github.com/dennis-sabu/bootsift/blob/main/examples/brownout.txt).

```text
FAIL  |  BootSift  |  ESP32 serial capture
Boot markers: 2   Observed restarts: 1   Fault messages: 1
Boot 1  |  Line 3  |  brownout  |  Review power conditions around this message.
Findings describe the supplied log only. They do not establish a physical cause.
Violations: restart_limit, forbidden_event, missing_sequence
Incomplete milestone sequence in boots: [1]
```

BootSift recognizes brownouts, panics, heap corruption, task watchdogs and interrupt watchdogs. Clipped lines and unsupported prefixes can hide faults. Read the [validation record](https://github.com/dennis-sabu/bootsift/blob/main/docs/validation.md) before relying on a result.

## Try the Windows ZIP

Get the Windows x64 archive from [GitHub Releases](https://github.com/dennis-sabu/bootsift/releases). Extract the whole folder and open PowerShell beside bootsift.exe. Windows x64 needs the Microsoft Visual C++ runtime (VCRUNTIME140.dll). Blood is only needed to build from source.

```powershell
.\bootsift.exe analyze examples/brownout.txt
.\bootsift.exe test examples/healthy.txt --rules examples/boot.json
.\bootsift.exe test examples/brownout.txt --rules examples/boot.json --format json
$LASTEXITCODE
```

The healthy example passes. The brownout test returns 1 because the first boot reports a brownout on line 3 and ends before readiness. The restart on line 4 also exceeds the policy limit. Reaching readiness on line 6 cannot repair the earlier failure.

## Use your own capture

Replace the example path with a saved UTF-8 file. Use LF or CRLF. BootSift accepts a leading BOM, ANSI SGR colors and Arduino timestamps like `12:34:56.789 -> `. Limits are 32 MiB per capture, 16 KiB per line, 10,001 boot markers and 10,000 findings. Unsupported prefixes can hide matches.

A marker such as `rst:0x1 (POWERON_RESET),boot:0x13 (SPI_FAST_FLASH_BOOT)` starts a boot. JSON schema 1 uses one-based line and boot numbers. Session 0 covers events before the first marker. Without markers, restarts are unknown (`null`) and a policy test fails. Both commands accept `--format json`.

Copy examples/boot.json to customize the policy. All four fields are required. Unknown and duplicate keys are rejected. Keep the file within 16 KiB.

- `version` must be 1.
- `required_in_order` lists 1–32 exact, case-sensitive lines per boot. Other lines may intervene. Each entry holds 1–128 printable ASCII characters without leading or trailing spaces.
- `forbid` lists unique event names from the example. It applies to the entire file, including the preamble.
- `max_restarts` is an integer from 0 to 10,000.

Exit 0 means analysis completed or a policy passed. Analysis can report faults and still exit 0. Exit 1 means policy failure, 2 means invalid arguments or content, and 3 means an I/O or resource limit error.

## Build from the source repository

Use PowerShell 7.2+, Blood 0.0.30 and Clang 16+. Windows also needs C++ build tools, Windows SDK and lld-link. With Blood on PATH, run the following from the repository root.

```powershell
pwsh -NoProfile -File tools/build.ps1 -Stress
python -I tools/verify.py --bin build/bootsift.exe
```

On Linux use python3 and build/bootsift. The Python check requires 3.10+ and is optional. The build runs check, lint, unit tests and native CLI checks before copying the executable to build/. The stress option includes boundary tests and a 10 MiB benchmark.

For a local Windows ZIP and SHA-256 file under dist/, run the following with the official Blood archive. Both scripts accept `-Archive` to verify and extract the compiler or `-Compiler` for a trusted installation.

```powershell
pwsh -NoProfile -File tools/package-windows.ps1 -Archive "$HOME/Downloads/blood-0.0.30-windows-x86_64.zip"
```

## Contribute

Start with a [synthetic test case](https://github.com/dennis-sabu/bootsift/blob/main/CONTRIBUTING.md) or [report a detection issue](https://github.com/dennis-sabu/bootsift/issues/new/choose). Keep real device logs private. Follow the [code of conduct](https://github.com/dennis-sabu/bootsift/blob/main/CODE_OF_CONDUCT.md) and [security policy](https://github.com/dennis-sabu/bootsift/blob/main/SECURITY.md).
