# Phase 0 — Blood feasibility

The implementation and its unit tests use Blood. PowerShell handles release verification and process orchestration. The existing Python fixture checker only checks annotations for the full CLI. It is independent of the native build.

## Run the probe

Use PowerShell 7.2 or newer, tar, Clang 16+ and [Blood 0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30). Windows also requires the C++ build tools, Windows SDK and lld-link. Start from the repository root. Set BLOOD_CC if your Clang executable is outside PATH.

Windows x64 with the original ZIP in Downloads

```powershell
pwsh -NoProfile -File ./tools/phase0.ps1 -Archive "$HOME/Downloads/blood-0.0.30-windows-x86_64.zip"
```

Linux x64 with the official archive

```sh
pwsh -NoProfile -File ./tools/phase0.ps1 -Archive "$HOME/Downloads/blood-0.0.30-linux-x86_64.tar.gz"
```

With a trusted installed compiler, omit the archive argument or supply `-Compiler` and a full executable path. Use `-Preflight` for a host-only check. Archive mode validates the published SHA-256 before extraction. Each run uses a fresh directory under the ignored build folder. No global install is needed.

The runner checks the compiler version, copies the Blood package into a clean directory, runs check, lint, test and build, and runs the resulting executable outside that source directory. Its nine cases cover a single boot, a reboot, no marker, the exact byte limit, duplicate and unknown fields, invalid UTF-8, an oversized capture and a missing file.

## Interpret the probe

Use only synthetic captures under the 16 KiB probe limit. A literal `rst:0x` prefix marks a boot in this probe. There is no full ESP32 signature validation yet. Its config file is `tests/probe.json`. The future policy file `examples/boot.json` is intentionally unsupported.

| Fixture | Expected stdout | Exit |
|---|---|---:|
| healthy.txt | `{"boot_lines":[1],"restarts":0}` | 0 |
| brownout.txt | `{"boot_lines":[1,4],"restarts":1}` | 0 |
| partial.txt | `{"boot_lines":[],"restarts":null}` | 1 |

Exit 0 means a marker was found. It says nothing about device health. Exit 2 means invalid input or config. Exit 3 means a read, limit or output error. The full CLI analyze and test commands have their own contract.

## Evidence required before moving on

- [x] Run the Windows x64 native workflow locally and record the verified compiler, tests and output.
- [ ] Repeat on Linux x64, comparing the exact same expectations.
- [ ] Verify the built probe on a clean host without Blood and record runtime dependencies.
- [ ] Record the five user interviews in anonymized aggregate, with a decision about which workflow to prioritize. No outreach or log sharing without permission.

### Windows verification on 1 January 2027

The original Windows x64 archive matched SHA-256 `cd2afe5aeeb4a63d72cf7800b27bb349a99b069ddbae7592852778dbf9fddbec`. The isolated archive build used Blood 0.0.30 (#29ac5249), Clang 19.0.1 and LLD 22.1.2. Check passed, lint returned zero findings, six native tests passed and all nine smoke checks passed. The three reports matched the table above.

The probe also ran in an isolated working folder with compiler variables cleared and only Windows system directories on PATH. Its import table included VCRUNTIME140.dll and Windows system and Universal CRT libraries. A separate clean machine still needs verification. Linux x64 LLVM IR generation succeeded, but the Windows cross-linker lacked the target C runtime and libraries. No Linux result or hosted CI run is claimed.

Do not mark these items complete on the strength of preflight checks or a YAML parse.
