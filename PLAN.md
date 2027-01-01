# BootSift | Production and open-source plan

**Planning baseline · 1 January 2027 · Historical roadmap · See README.md for current status**

**The promise**

Give a firmware developer an answer to one question in under a minute. Did every recorded boot reach the expected milestones, and if one failed, where should I start reading?

**First demonstration**

A sensor starts, the board reports a brownout, and the next startup reaches `app ready`. Searching for the last success hides the first failure. BootSift should point to line 3, show two observed boots, and fail the check even though the final line looks healthy. That is the entire first demo.

| Decision | Proposed baseline |
|---|---|
| First audience | ESP32 developers reviewing saved UART text on Windows or Linux |
| First deliverable | Downloadable offline CLI with `analyze` and `test` |
| Core technology | Blood 0.0.30 for the first feasibility test, version pinned per release |
| First success target | Three independent developers can explain a failed boot and repeat the check without help |
| Calendar estimate | 8–12 weeks to a public beta at 10 hours per week, subject to compiler and hardware evidence |
| Cost ceiling | Aim for ₹0 in new recurring costs. Use existing hardware, local tests and public documentation. Check quotas before enabling hosted runs. |
| Repository | [dennis-sabu/bootsift](https://github.com/dennis-sabu/bootsift), command `bootsift`, MIT. |
| Initial state | Planning kit, synthetic examples and fixture checks. No compiled analyzer, hardware qualification or hosted CI result. |

The original name Tracekit overlaps an existing [developer CLI](https://tracekit.dev/docs/integration/cli). Use BootSift provisionally. Before publication, confirm the repository, executable name, relevant registries, applicable naming rights and license choice. No trademark clearance is implied.

## 1. Validate a real workflow

The primary user already saves output from ESP-IDF Monitor, Arduino Serial Monitor or another serial terminal. They have a log file and a suspected regression. A second user is a maintainer who needs a repeatable check in an existing test pipeline. Neither should need Blood installed to run a release.

[PinScope](https://pinscope.dev/tools/esp32-serial-monitor) already explains live ESP32 faults. [pytest-embedded](https://docs.espressif.com/projects/pytest-embedded/en/latest/usages/expecting.html) provides serial expectations for automated testing. The bet to test is whether replaying multi-boot captures against a small, shareable policy saves work for developers who have a file but no board connected.

### Before investing in a dashboard

1. Recruit five developers from at least two independent teams. Include an Arduino user, an ESP-IDF user and someone who maintains tests. Ask them to demonstrate the last time a board restarted unexpectedly.
2. Record how they found the error, what they missed, time taken and whether the problem recurred. Ask which output they would paste into a bug report. Keep private logs on their machines.
3. Give them two comparable captures, one using their usual workflow and the other using the prototype. Alternate the order. Measure correct identification of the first failing boot, elapsed time and requests for help.
4. Continue if at least three report a recurring need and two agree to retry on another build. If interest is mostly in live capture, validate that separately before adding a serial stack. If existing tools solve the task, narrow the scope to a useful integration.

**Do not promise** automatic root-cause diagnosis, physical reset counts, safe-to-fly decisions or exhaustive crash detection. A log is incomplete evidence. A power interruption can even truncate a brownout message. A successful check only describes the supplied bytes under the selected rules.

## 2. What ships and when

| Milestone | User outcome | Exit evidence |
|---|---|---|
| M0 · Feasibility | Build from a clean checkout and read a synthetic capture | Pinned toolchain, working build on Windows and Linux, typed JSON and line-reading spike |
| M1 · v0.1.0-alpha.1 | Explain the first observed fault in a file | `analyze` returns deterministic text and JSON for the reference cases |
| M2 · v0.1.0-alpha.2 | Fail a build on a forbidden event, restart limit or missed milestone | Both commands pass all contract cases and invalid-input tests |
| M3 · v0.1.0-beta.1 | Install a binary and reproduce the two-boot demo without source | Clean-machine installs, external testers, release evidence and public contribution path |
| M4 · v0.2 | Compare the same milestones across two captures | Matched sessions, first differing milestone, regression fixtures and no invented timing |
| M5 · v1.0 | Rely on a documented interface in a real workflow | All stability, support, privacy and release gates below are met |

Keep USB capture, firmware flashing, device control, arbitrary executable plugins, online accounts, AI, cloud log storage and a graphical dashboard outside the first beta. No external service or API key is required. Start with the classic ESP32 ROM format. ESP32-S3, C3, STM32, VEGA and other formats require separate examples and verification.

## 3. The user experience

These are target commands. The starter kit contains the inputs and expected outputs, not a runnable Blood binary.

```sh
bootsift analyze examples/brownout.txt
bootsift analyze examples/brownout.txt --format json
bootsift test examples/brownout.txt --rules examples/boot.json
bootsift test examples/healthy.txt --rules examples/boot.json --format json
bootsift --version
bootsift --help
```

Sample file `examples/brownout.txt`

```text
rst:0x1 (POWERON_RESET),boot:0x13 (SPI_FAST_FLASH_BOOT)
sensor ready
Brownout detector was triggered
rst:0xc (SW_CPU_RESET),boot:0x13 (SPI_FAST_FLASH_BOOT)
sensor ready
app ready
```

Expected human-readable test output

```text
FAIL   2 boot markers    1 observed restart    1 fault message
Boot 1   lines 1–3   missing "app ready"
Line 3   brownout detector message
Boot 2   lines 4–6   milestones complete
Check    Review the power conditions around the first boot.
Limits   The log does not identify the failing component.
```

The quoted milestone comes from the policy. Render escaped, length-limited policy text in human mode only. Do not echo raw log lines. Show the earliest finding and any earlier missing milestone separately. Never imply the first finding caused the restart.

### Command contract

| Condition | Exit | Output |
|---|---:|---|
| Help, version, valid analysis or passing test | 0 | stdout |
| Complete test with at least one violation | 1 | stdout, including violations |
| Unknown option, missing rules, invalid policy, empty or malformed input | 2 | Short diagnostic on stderr |
| File open/read failure or resource limit | 3 | Short diagnostic on stderr |
| Unexpected internal failure | 4 | Stable diagnostic code on stderr |

Default format is plain UTF-8 text. JSON mode emits exactly one UTF-8 object and a final LF on stdout. Normal exits 0 and 1 leave stderr empty. On errors 2–4 emit no partial report, omit paths and raw data, and include a stable code plus location if known. Define `--` for filenames beginning with a dash. Accept regular files only for the first beta. Skip stdin and devices until streaming limits and cancellation are tested.

### Policy v1

```json
{
  "version": 1,
  "required_in_order": [
    "sensor ready",
    "app ready"
  ],
  "forbid": [
    "brownout",
    "panic",
    "task_watchdog",
    "interrupt_watchdog",
    "heap_corruption"
  ],
  "max_restarts": 0
}
```

- Require all four keys. Reject unknown and duplicate keys, unsupported versions, non-integer numeric fields, missing values and unknown event names. No expressions, pattern language, file includes or shell execution.
- `required_in_order` contains 1–32 printable ASCII literals of 1–128 characters, without outer whitespace. Case-sensitive full-line matches use distinct lines in the same session. Other lines may intervene. Each boot starts with the first milestone pending. A repeated milestone requires another line.
- `forbid` is a unique array of zero to five supported event IDs. Apply it to every event, including those before the first boot marker. `max_restarts` is an integer from 0 to 10,000. All examples use zero.
- Each marker closes the previous session. End of file closes the last one. Incomplete sessions fail conservatively, including a capture that ends too soon. A user can recapture the log. Without a marker, report `no_boot` and skip sequence and restart checks.
- Deduplicate violations in the fixed order `no_boot`, `restart_limit`, `forbidden_event`, `missing_sequence`. A successful last boot never clears earlier violations. No timeouts inferred from file length or line count.

### JSON v1

Expected `test` output for the brownout example

```json
{
  "schema": 1,
  "boot_lines": [
    1,
    4
  ],
  "restarts": 1,
  "events": [
    {
      "line": 3,
      "kind": "brownout",
      "session": 1
    }
  ],
  "violations": [
    "restart_limit",
    "forbidden_event",
    "missing_sequence"
  ]
}
```

`analyze` omits `violations`. All line numbers are one-based physical positions, including blank lines. Session 0 means the preamble. Subsequent sessions are one-based. `restarts` is null when there is no marker, otherwise the marker count minus one. Preserve event order and duplicate messages. Two messages are not proof of two physical failures. JSON excludes timestamps, machine paths, copied text and secrets. Consumers must tolerate new optional fields after a documented schema update. Freeze these initial examples for beta testing.

## 4. Implementation design

Keep a single Blood package initially. Use a thin CLI and a deterministic parser that accepts lines and policy values without filesystem access. A test should be able to feed synthetic inputs directly to the parser.

| Boundary | Responsibility | Test seam |
|---|---|---|
| CLI | Options, help, input selection, error mapping | Run compiled executable as a child process |
| Input | File type and byte limits, UTF-8, line splitting | Short reads, boundary sizes and read failures |
| Normalizer | Strip a leading BOM once, handle CRLF and known ANSI color codes, trim ASCII spaces and tabs | Same result across Windows and Linux |
| ESP32 profile | Recognize boot records and five anchored fault signatures | One positive, negative and incomplete example per signature |
| Session tracker | Number boots, preserve preamble, close each boot once | Repeated markers, end of file, missing markers |
| Rule evaluator | Validate policy and track the next expected milestone per boot | Table-driven state tests independent of I/O |
| Reporter | Text hints and ordered, versioned JSON | Golden examples, control characters and leak checks |

### Recognition rules for the first profile

| Event or boundary | Recognition after normalization | Avoid |
|---|---|---|
| Boot | Line starts with `rst:0x`, hex code, parenthesized reason, `,boot:0x` and hex mode | A lone word “reset” or a number in user text |
| `brownout` | Exact line `Brownout detector was triggered` | Partial or quoted messages |
| `panic` | Anchored `Guru Meditation Error: Core`, core index and `panic'ed` with a reason | Treating each frame in the backtrace as another panic |
| `task_watchdog` | `Task watchdog got triggered.` at the start, optionally after a recognized `E (digits) task_wdt: ` prefix | A configuration or informational watchdog message |
| `interrupt_watchdog` | `Interrupt wdt timeout on CPU` followed by a core number, standalone or in an anchored panic reason | Counting the same panic twice |
| `heap_corruption` | Anchored `CORRUPT HEAP:` followed by a nonempty description | Generic heap usage statistics |

Priority is boot marker, specific watchdog, brownout, heap corruption, then generic panic. At most one event per physical line. Do not discard unknown lines before milestone matching. Preserve the original line number through normalization. Expand prefixes only from evidence. Unsupported monitor timestamps can prevent recognition and must be documented.

### Bounds and failure behavior

For the beta, cap the log at 32 MiB, each physical line at 16 KiB excluding LF or CRLF, policy at 16 KiB, marker count at 10,001 and events at 10,000. Reject malformed UTF-8, NUL, stray carriage returns and whitespace-only input. Allow an unterminated final line. Reject unsupported control sequences instead of rendering them. Validate limits while reading, including when a file grows. Avoid allocating the entire input or rescanning it per rule.

Scan once. On a marker finalize the last session, reset the milestone cursor and record the new line. For other lines classify one event, update the forbidden flag, and advance at most one milestone if inside a session. Finalize once at EOF. Retain bounded event and boot lists plus compact failure summaries. Time should scale linearly with input bytes for the fixed profile. Measure memory with the worst valid input.

## 5. Engineering schedule and issue backlog

The estimates cover one student developer. They include test writing and documentation. A failed feasibility check or missing hardware evidence extends the schedule. The budget below totals 100 hours. A public beta is the target at that point. Version 1.0 has separate evidence requirements.

| ID | Weeks | Work item | Depends on | Hours | Acceptance test |
|---|---|---|---|---:|---|
| B01 | 1 | Interview users and document two workflows | — | 4 | Five conversations and a recorded go, narrow or pause decision |
| B02 | 1 | Verify pinned Blood environment | — | 4 | Fresh Windows and Linux sample builds, versions and checksum records |
| B03 | 1–2 | Prototype line reading, JSON, exit codes and binary distribution | B02 | 6 | Run on a clean machine without Blood. Confirm duplicate-key handling and limits |
| B04 | 2 | Establish package and native CI | B03 | 4 | Clean builds run check, lint, test and build on both systems |
| B05 | 2–3 | Read bounded logs and normalize lines | B04 | 7 | Encoding, control and limit cases pass |
| B06 | 3 | Implement boot/session tracking | B05 | 5 | Preamble, consecutive markers, incomplete last boot and EOF covered |
| B07 | 4 | Implement five ESP32 signatures | B06 | 7 | Positive, negative and truncated tests per signature |
| B08 | 4–5 | Add analyze, text and JSON output | B07 | 6 | All analysis examples pass and no unrelated log text appears |
| B09 | 5 | Add strict JSON policy validation | B03 | 5 | Unknown keys, duplicates and bad values fail with exit 2 |
| B10 | 5–6 | Implement per-boot rules and test command | B08, B09 | 7 | Both commands pass the full fixture suite |
| B11 | 6–7 | Exercise invalid files, stress and privacy cases | B10 | 7 | No hangs, stack traces, unsafe echo or silent truncation |
| B12 | 7–8 | Collect and label independent hardware evidence | B01, B08 | 8 | Reviewers agree on expected output and limitations |
| B13 | 8 | Prepare quickstart, issue forms and first contribution walkthrough | B10 | 5 | Newcomer adds a synthetic test with no hardware |
| B14 | 9 | Build archives and run install and rollback drills | B11 | 7 | Fresh machines reproduce expected results with release assets |
| B15 | 9–10 | Conduct usability sessions and fix blockers | B12, B13, B14 | 8 | Three independent successful users and no open release blockers |
| B16 | 10 | Review name, license, repository settings and beta release | B15 | 4 | Evidence reviewed, publication approved, release checklist complete |
| B17 | 10 | Prepare a 45-second demo and triage starter issues | B16 | 6 | Reproducible demo and three scoped contributor tasks |

### First development session

1. Run `python -I tools/verify.py` from the starter repository. Read `examples/brownout.txt` and `tests/cases.json`. The checker validates annotations. It cannot establish parser accuracy on its own.
2. Obtain the official [Blood v0.0.30 release](https://github.com/anomalyco/blood/releases/tag/v0.0.30) for the target system. Verify its published checksum independently before execution. Keep the compiler outside version control.
3. In the existing Windows setup workspace the local helper accepts the original Windows ZIP and supports `-Local -CheckOnly` for a preflight. The full local setup also creates a separate hello sample. Run it outside the starter repository. Keep local tool paths out of public docs.
4. Verify `blood --version`, then build a disposable `blood new` sample. Check `blood pkg search json` and `blood map --sig 'std.*json*'` and consult the pinned help for CLI, file and JSON APIs. Confirm the generated package layout before adding source to the repository.
5. Read the six-line fixture, preserve physical line numbers and print just the two boot marker positions. Add one test that fails if the first marker is counted as a restart. Build and run the native executable separately.
6. Record command output, compiler checksum, host, dependencies and limitations in a build note. If bounded I/O, JSON validation or standalone packaging fails after the spike, document the blocker. Try a verified version in an isolated branch. Get agreement before changing languages or dropping support.

## 6. Verification and release gates

### Automated testing

The starter kit has 12 synthetic captures, one example policy and expected analysis and test reports. `python -I tools/verify.py --bin PATH_TO_TRUSTED_BINARY` will check 24 actual CLI invocations when a binary exists. Review event labels independently. The checker verifies consistency and expected exit behavior, not the correctness of every label.

| Suite | Required checks |
|---|---|
| Examples | Healthy, brownout recovery, milestones split across boots, missing marker, late panic, both watchdogs, heap fault, order reversal, near miss, preamble, repeated markers and privacy sentinel |
| Parser | LF, CRLF, UTF-8 BOM, ANSI colors, empty lines, missing final newline, malformed input, one-byte reads and EOF |
| Rules | Empty forbid array, repeated milestone, prefix lookalikes, duplicate key, unknown field, invalid enum, zero and maximum restart limits |
| CLI | All documented exits, unknown flags, paths with spaces and Unicode, dash-prefixed names, missing file, directory, failed read, destination pipe closure |
| Resource bounds | Exactly at and one over every bound, oversized single line, growing file, dense faults, invalid randomized bytes and hang timeout |
| Privacy | Seed fake network identifiers, addresses, keys, terminal escapes and HTML. Assert no raw content in text, JSON, errors, CI logs or uploaded artifacts |
| Invariants | Adding unrelated lines preserves event types and session IDs. Moving a milestone across a boot must never combine sessions. Repeated analysis produces identical JSON |
| Portability | Compare normalized JSON and exit codes on Windows x64 and Linux x64. Document the tested OS, runtime and libc requirements |
| Supply chain | Checksum mismatch stops installation. Clean release assets contain only reviewed binaries, docs, license and example files |

### Field validation

Use existing benign, authorized captures or simulated failures. No deliberate brownouts, fault injection into flight hardware or changes to operational vehicles are needed. Keep original captures local. Publish only synthetic or explicitly approved, manually sanitized material.

- **Beta minimum** — Review 20 independently labeled captures across at least two physical classic ESP32 boards and two toolchain or monitor configurations. Include healthy boots, repeated boots and partial captures. Mark signatures without real examples as experimental.
- **Stable minimum** — Hold back at least 50 separate captures from three independent users, including 20 healthy captures. Include at least five real positive examples per signature advertised as stable. Split by device or recording session to prevent duplicate clips reaching both tuning and evaluation sets.
- **Scoring** — Count exact event type and physical line matches. Record true positives, false positives and missed events per class. Precision = TP / (TP + FP). Recall = TP / (TP + FN). Report raw counts and mark zero denominators unevaluated. Require ≥95% precision and ≥90% recall per stable class, correct session boundaries on the supported set and zero false passes on known failing policies. Small samples remain uncertain. Publish the sample size.
- **Performance targets** — On a documented reference laptop, use a release build and a fixed 10 MiB test file. After a warm-up, record the median and slowest of ten runs. Aim for median under 1 second and peak process memory below 128 MiB. Record OS, CPU, filesystem and toolchain. These are targets, not measured results.

### Readiness checklist for 1.0

- [ ] Two successive beta builds pass all checks on a clean Windows and Linux environment.
- [ ] All stable profiles meet the field thresholds. Unknown or unsupported formats are described explicitly.
- [ ] At least two independent teams use the tool on a second firmware revision. They can explain what a pass proves.
- [ ] At least 30 days of beta feedback reviewed. No unresolved data disclosure, false-pass, crash, hang, broken-install or release-integrity blockers.
- [ ] CLI flags, schema, defaults, exit codes, limits, migration policy and platform matrix are frozen and documented.
- [ ] Distribution, private reporting, rollback and maintenance ownership are verified by the maintainer.
- [ ] Changelog includes limitations, evidence counts, known issues, dependency versions and upgrade steps.

## 7. Repository, security and release operations

### Layout

| Location | Contents |
|---|---|
| `README.md`, `PLAN.md` | Project status, demo and full roadmap |
| `examples/`, `tests/cases.json` | Reviewable inputs, policy and expected reports |
| `tools/verify.py` | Python standard-library development check, independent of the future runtime |
| `.github/` | Contract workflow, issue forms and PR template |
| `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md` | Review process, conduct and disclosure route |
| `LICENSE`, `CHANGELOG.md` | Proposed MIT terms and unreleased work |
| Future package files | Use the layout generated by the pinned Blood toolchain. Add parser, rules, CLI, unit tests and a lockfile if generated |
| Future `docs/` | Installation, platform evidence, profile format, troubleshooting, release procedure and architecture decisions |

### Security model

Treat captures, filenames, policies and pull requests as untrusted. Run without administrator privileges. No automatic network calls, background update checks, telemetry, hidden configuration search or writes beside the input. Do not use a shell to process logs. Limit outputs and escape policy strings. Do not load code from a log, rule file or plugin directory.

Synthetic examples belong in the repository. Put raw recordings outside it. A gitignore cannot guarantee privacy. Inspect staged changes and archives for identifiers, host paths, board IDs, Wi-Fi data, location, tokens and private logs. Keep release credentials out of pull-request jobs. For future HTML reports encode untrusted values as text and block active content and remote requests.

### GitHub setup before opening the repository

1. Confirm publishing permission, repository visibility, owner, working name and MIT license. Check ownership and licenses for fixtures, dependencies and distributed runtimes. Do not publish private partner code or raw logs.
2. Use `main` with short-lived branches. Require a pull request and the passing contract check. Add native build checks once available. Require an independent approval when a second maintainer is available. Keep a documented solo review checklist until then.
3. Enable private vulnerability reporting and verify the route. Establish a private conduct-reporting contact. Enable secret scanning and push protection where available. Disable force pushes and branch deletion on main. Restrict release tags.
4. Add topics `esp32`, `embedded`, `serial-monitor`, `firmware-testing`, `blood` and `cli`. Use the description “Replay ESP32 serial logs and check every boot against a small JSON policy.”
5. Open only actionable issues with an owner, example, acceptance test and estimated effort. Use labels `bug`, `docs`, `good first issue`, `help wanted`, `profile` and `release blocker`. Keep security reports private.

### CI and releases

The included workflow validates fixtures only. A green fixture job must never be presented as a passing firmware analyzer build.

1. On pull requests, use read-only permissions, hosted ephemeral runners, no deployment secrets, pinned action commits, no stored checkout credentials and short timeouts. Avoid executing fork code with privileged events. Review workflow changes separately.
2. After B03 add Windows and Linux jobs. Download exact compiler archives over HTTPS, verify approved per-platform hashes before extraction and fail closed on mismatch. Run `blood check`, `blood lint`, `blood test`, `blood build` and the binary contract checker. Add the negative and performance suites. Never use untrusted branch caches for release builds.
3. On an approved release tag, rebuild the reviewed commit, run clean-install tests, produce versioned Windows ZIP and Linux tar.gz archives, inventory bundled dependencies, generate SHA-256 sums and attach provenance or signatures when available. Document any unsigned binaries honestly.
4. Keep the release in draft until a reviewer downloads both archives, verifies checksums, runs the healthy and brownout examples outside the source tree, and checks help, version, exit codes and uninstallation. Normal uninstall removes the binary and any manually created PATH entry.
5. Publish only with authorization. If a release is defective, mark it affected, warn users, point to the last verified version, reproduce with a regression test and issue a new patch tag. Never silently replace a released binary. For a data leak, stop distribution and use a private advisory before public details.
6. After 1.0 use major versions for incompatible behavior or data formats, minor for compatible features and patch for corrections. Treat changes that turn a passing policy into a failure as behavior changes requiring explicit release notes. Maintain the latest stable branch and document security backports case by case.

## 8. Contributors and adoption

**First contribution path** — A developer with only Python 3.10+ can read a sample, add a synthetic capture, annotate the expected result, run the checker and open a focused pull request. A native contributor can then implement a signature against those cases. Nobody needs access to another developer's hardware logs.

### Three issues to open first

| Title | Scope | Acceptance condition |
|---|---|---|
| Add an empty boot between two successful boots | One synthetic text file and its expected reports | Three markers, two observed restarts and a missing sequence in the middle boot |
| Add a panic-like documentation line | One negative fixture | A quoted panic is ignored while both normal milestones still pass |
| Write the saved-log quickstart | Show how to save plain serial output and test it locally | A newcomer identifies a marker and avoids publishing raw data |

For each new detector require a documented signature, a sanitized positive case, a negative lookalike, a truncated case, an explanation of uncertainty and a reviewer. For new board profiles require two independent sample sources, a maintainer and a support matrix entry. Keep executable extensions out of the beta.

The maintainer owns releases, compatibility and disclosures. Reviewers check evidence and tests. Contributors keep changes small and licensed. Acknowledge meaningful reports within a target of seven days when capacity allows. Close stale proposals only after explaining the decision. Add another maintainer after repeated reviews and explicit agreement, using the least access needed.

### Launch sequence

1. **Private pilot** — Run the two-boot demo with five users. Record whether they can explain the failure without help. Fix installation and confusing wording first.
2. **Public beta** — After approval, lead the README with a 45-second recording. Show a misleading final success, the exact failing line, the test exit code and a passing rerun. Use only synthetic data. Provide direct release links, verification steps and three contributor tasks.
3. **Community feedback** — Prepare one technical post for a relevant embedded community and one for Blood developers. Follow community rules. Ask for unsupported formats and reproducible cases. Never post automatic promotional issues in upstream repositories.
4. **Upstream contribution** — Search existing Blood issues. If the project exposes a genuine bug, confirm it on a current release before submitting a minimal report under the [upstream rules](https://github.com/anomalyco/blood/blob/dev/CONTRIBUTING.md). For a conventional first PR, consider a verified example or documentation improvement in [pytest-embedded](https://github.com/espressif/pytest-embedded/blob/main/CONTRIBUTING.md).
5. **First 30 days after launch** — Aim for ten voluntarily confirmed users, three repeat users, two accepted external contributions and one independently reproduced firmware regression. Track repeat use through voluntary feedback. Review unresolved bugs, response time, downloads and stars separately. Downloads and stars cannot establish active usage.

### Risk register

| Risk | Early warning | Response |
|---|---|---|
| Compiler churn | A clean build breaks after an upgrade | Pin compiler and archives. Test upgrades in isolation. Preserve the last working build |
| Too few Blood contributors | People abandon setup | Keep fixtures, docs and profile review accessible without Blood. Distribute binaries |
| False confidence | An incomplete capture appears healthy | Fail closed on missing markers or milestones. Show coverage limits in the quickstart |
| Poor differentiation | Developers prefer their current tool | Measure time saved on repeat checks before building more integrations |
| Raw logs leak | Issues contain device IDs or credentials | Discourage uploads, use private reporting, review sanitized examples and revoke exposed secrets |
| Scope creep | Dashboard or hardware requests block CLI fixes | Triage separately and require repeat demand plus a named maintainer |
| Student time or cost | Reviews stall or CI exceeds available quota | Reduce the supported matrix before lowering quality. Run heavy tests locally. Disable paid usage |

## 9. After the beta

**First extension — compare.** Match sessions by ordinal and optionally a user-selected session. Identify the first missing or changed milestone, new or removed fault types and changes in restart count. Show unmatched boots separately. Never conceal a new error by dropping every numeric value. Test different timestamp formats, shifted line numbers, repeated boots, extra messages and truncated captures. Compare elapsed time only when both captures have a verified compatible clock.

**Second extension — reuse the CLI.** Add a documented GitHub Actions example that checks a locally produced file, preserves exit codes and never publishes private logs. Add a self-contained HTML report only if users need to share a sanitized summary.

**Third extension — additional profiles.** Select the next board by sample availability and repeat demand. A VEGA profile is a candidate if authorized bench logs and a reviewer are available. Capture support should remain read-only and opt-in. Verify port ownership, reconnection, baud settings and reset-line behavior before adding live monitoring. Keep firmware updates and commands out of scope.

**Later experiments.** Validate a browser-only WebAssembly build against the same fixtures before designing a web UI. Consider a VS Code extension only after developers repeatedly use the CLI. Use the same engine and schema across interfaces.

## 10. Reference material

- [Blood source and maturity](https://github.com/anomalyco/blood) and [pinned release](https://github.com/anomalyco/blood/releases/tag/v0.0.30) for compiler assumptions.
- [Espressif boot mode selection](https://docs.espressif.com/projects/esptool/en/latest/esp32/advanced-topics/boot-mode-selection.html) for reset markers.
- [ESP-IDF fatal errors](https://docs.espressif.com/projects/esp-idf/en/stable/esp32/api-guides/fatal-errors.html) and [watchdog documentation](https://docs.espressif.com/projects/esp-idf/en/stable/esp32/api-reference/system/wdts.html) for fault signatures and their limitations.
- [GitHub Actions secure use](https://docs.github.com/en/actions/reference/security/secure-use) and [private reporting configuration](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/configure-vulnerability-reporting/configure-for-a-repository) for repository administration.

The estimates, release thresholds and usage targets above are project proposals. They are not vendor guarantees or measured results.
