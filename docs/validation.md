# BootSift validation record

## Windows x64 development results

Blood 0.0.30 on Windows x64, AMD Ryzen 7 7840HS, Clang 19.0.1, LLD 22.1.2. The generic CPU release build passed 20 Blood tests and 91 process invocations. The suite checks both JSON commands, policy failures, invalid UTF-8, unsupported control codes, non-file inputs, limits, diagnostics, privacy sentinels and stress cases. The 10 MiB workload uses 128-byte lines without faults. Ten warm runs after one warmup took a median 55.5 ms and a maximum 57 ms in one run. Sampled peak working set was 4,980,736 bytes. These numbers vary by host, filesystem and capture. Sampling may miss short peaks.

## External examples

Four public excerpts were separately compared to manually identified marker and fault lines. Line numbers are relative to the excerpt. Raw data stays outside the repository and release archives. These are exploratory replays, not controlled device tests.

| Source | Selected text | Observed behavior |
|---|---|---|
| [esp32-camera #115](https://github.com/espressif/esp32-camera/issues/115) | Issue body lines 6–22 | Marker 3, brownout 16 |
| [arduino-esp32 #3798](https://github.com/espressif/arduino-esp32/issues/3798) | Lines 6–10 | Marker 3, no supported fault line. A reset reason alone does not establish a watchdog event |
| [arduino-esp32 #7534](https://github.com/espressif/arduino-esp32/issues/7534) | Lines 115–160 | Marker 4, panic 18 |
| [arduino-esp32 #4963](https://github.com/espressif/arduino-esp32/issues/4963) | Lines 14–36 | Missed the incomplete timestamp on line 1 and the panic joined to application output on line 13 |

The final case is a known false negative. Complete Arduino timestamps with the exact HH:MM:SS.mmm arrow prefix are supported. A clipped prefix or missing line break is not reconstructed. Never equate an empty event list with healthy hardware.

## Physical device check still required

1. Use saved logs from a permitted, non-operational bench setup. BootSift never needs to open a serial port. Use ordinary starts and existing fault examples. Do not intentionally cause electrical faults.
2. Keep real captures outside the repository. Use an anonymous ID per capture. Record board family, firmware version, monitor, timestamp setting, start/end completeness and any line truncation. Avoid names, addresses and serial numbers.
3. Before running the CLI, independently label marker lines, fault kinds and lines, expected policy violations and expected exit. Resolve reviewer disagreements before scoring. Keep the original labels.
4. Run both commands with JSON output. Compare markers and session numbers exactly. A true positive requires both the exact line and correct kind. Record false positives, missed events and policy false passes separately.
5. For beta, gather 20 independently labeled captures across at least two physical classic ESP32 boards and two monitor or toolchain configurations. Keep unsupported signatures experimental. Collect five developer interviews and three successful unassisted installations.
6. For stable qualification follow the larger held-out sample requirements in PLAN.md. Do not reuse tuning data or the examples above as held-out evidence. Verify a clean Windows host, Linux x64, CI, upgrades and rollback before publication.
