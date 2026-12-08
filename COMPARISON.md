# Locus against Claude's Python and Rust

Each 2025 day, re-solved in 2026 as practice, three fresh Claude sessions solve the same puzzle with the
same model and the same example-first workflow: one in Locus, one in Python, one in Rust, none seeing
another's code (protocol in [BASELINE.md](BASELINE.md)). Answers are checked against the user's own
2025 Python (`user-python.csv` has its whole-process times). Written by `scripts\baseline.ps1`; do not
edit by hand.

Iteration (from each language's toolchain log): minutes from the session's start on a part to the first
test run that passed that part's example ("Example"), and to the first run that printed the final
answer ("Answer"). Part 2 counts from when its text arrived. "Total" adds the two answer times. Commands
are test, run and check calls through the wrapper scripts, up to the run that printed both answers;
"Failed" are those that exited with an
error; the mistake columns count compile or syntax errors, failing tests and runtime errors.
"Size" is non-whitespace characters without comments, the example or tests (`scripts\size.py`).

Release speed, on the same input, median of several fresh processes on 13th Gen Intel(R) Core(TM) i5-13600K: part times are inside
the process with parsing included; "Whole run" is the process, which for Locus includes compiling the
`.loc` file and for Python starting CPython; Rust was built with `cargo build --release` beforehand.
The best value of a day is in bold.

| Day | Language | Example 1 | Answer 1 | Example 2 | Answer 2 | Total | Commands | Failed | Compile errors | Failing tests | Runtime errors | Size | Part 1 | Part 2 | Whole run |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Locus go 0.1.0 | 0:14 | 0:14 | 0:11 | 0:11 | 0:25 | **4** | **0** | 0 | 0 | 0 | 498 | 0.59 ms | 0.64 ms | 9.70 ms |
| 1 | Python 3.14.1 | 0:11 | 0:11 | 0:10 | 0:10 | **0:21** | **4** | **0** | 0 | 0 | 0 | **374** | 0.78 ms | 0.83 ms | 81 ms |
| 1 | Rust 1.100.1 | 0:11 | 0:14 | 0:12 | 0:14 | 0:28 | **4** | **0** | 0 | 0 | 0 | 556 | **0.06 ms** | **0.06 ms** | **6.30 ms** |
| 2 | Locus go 0.1.0 | 0:26 | 0:26 | 0:27 | 0:27 | 0:53 | **4** | **0** | 0 | 0 | 0 | **563** | 0.16 ms | 0.20 ms | 8.40 ms |
| 2 | Python 3.14.1 | 0:13 | 0:15 | 0:15 | 0:17 | **0:32** | **4** | **0** | 0 | 0 | 0 | 674 | 0.12 ms | 0.15 ms | 79 ms |
| 2 | Rust 1.100.1 | 0:17 | 0:20 | 0:16 | 0:17 | 0:37 | **4** | **0** | 0 | 0 | 0 | 1044 | **0.01 ms** | **0.04 ms** | **6.30 ms** |

## All days (1, 2)

Sums over the days where every language reached both answers and was timed.

| Language | Total | Commands | Failed | Compile errors | Failing tests | Runtime errors | Size | Part 1 + Part 2 | Whole runs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Locus go 0.1.0 | 1:18 | 8 | 0 | 0 | 0 | 0 | 1061 | 1.60 ms | 18 ms |
| Python 3.14.1 | 0:53 | 8 | 0 | 0 | 0 | 0 | 1048 | 1.87 ms | 160 ms |
| Rust 1.100.1 | 1:05 | 8 | 0 | 0 | 0 | 0 | 1600 | 0.17 ms | 13 ms |
