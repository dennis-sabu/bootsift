# Contributing to BootSift

Start with the [plan](PLAN.md) and the example closest to your change. Discuss new commands and device profiles before implementing them. Keep each pull request focused on one behavior.

## A first contribution without a board

1. Choose a missing scenario. For example, add a healthy boot followed by an empty boot and another healthy boot.
2. Create `examples/short-name.txt` with synthetic lines, plain UTF-8 and a final newline. No copied captures, Wi-Fi names, identifiers, credentials, binary dumps or private source.
3. Add one entry to `tests/cases.json` following `healthy`. Include a unique matching name, description, input, expected analyze and test objects, and test exit.
4. Count lines from one. Every canonical marker starts a session. Label preamble findings with session 0. Check the [policy](examples/boot.json) against each session in isolation.
5. Run `python -I tools/verify.py` with Python 3.10+. This checks annotation consistency. Review the signature and line numbers yourself. After building, repeat with `--bin build/bootsift.exe` on Windows or `--bin build/bootsift` on Linux.
6. Inspect your diff and remove private data. Open a PR with the expected outcome and test results. Mention anything you could not verify.

The fixture checker currently understands canonical unprefixed boot markers and plain milestone lines. Add parser-specific normalization cases to native tests or extend the checker in a separately reviewed change. Do not update expected results just to silence a failure.

## Review expectations

Use a short-lived branch. For new signatures include a reference, a complete positive case, a lookalike and a truncated case. For native changes report Blood version, OS and the results of check, lint, test and build. Do not include generated files, toolchains or executable dependencies. Confirm you have the rights to contribute under the [MIT license](LICENSE). Follow the [code of conduct](CODE_OF_CONDUCT.md).
