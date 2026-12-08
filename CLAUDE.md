# Advent of Code 2025

The user solved most of 2025 in Python (`python\dayNN\dayNN_partN.py`, their own code). From
2026-12-07 the same puzzles are solved again in Locus, the language built in the sibling repo `..\locus`,
as practice runs between 2026 puzzles: more puzzles mean more evidence of what an LLM writing Locus gets
wrong on the first try. Two fresh sessions solve each day in Python and Rust as a baseline
(BASELINE.md). If you are one of them, follow BASELINE.md and your brief, not "Solving a day" below.

This repo works like `..\AoC2026` (read its CLAUDE.md for anything not said here), with three
differences:

- **Answers are checked, never submitted.** AoC accepted these answers in 2025. `.\scripts\check-answer.ps1
  <day> <part> <answer>` prints `right`, `wrong` or `unknown` by comparing with what the user's Python
  prints on the same input, and never prints the right value. Use it where AoC2026 waits for the user's
  verdict. `unknown` (no user solution for that part, or it failed) means ask the user.
- **The user's Python is off limits until reflection.** Do not open `python\` while solving, in any of
  the three sessions. In the Locus session's reflection (step 8), read it next to Claude's Python and Rust:
  it is a human's solution to the same puzzle, and `user-python.csv` has its whole-process time per part
  (Python start-up included, so compare it with whole runs, not in-part times).
- **Claude's Python baseline lives in `claude-python\dayNN\dayNN.py`**, so it stays apart from the user's
  `python\`. Claude's Rust baseline is `rust\src\bin\dayNN.rs`, as in AoC2026.

## Layout

- `locus\dayNN\dayNN.loc`: the Locus solution, with the example in a `const` and `test` blocks.
- `locus\dayNN\dayNN_input.txt`: the user's input (gitignored). `.\scripts\fetch-input.ps1 <day>` downloads
  it for 2025 (its default year here); run it exactly in that form from this folder. The same rules as
  AoC2026 apply: never read, print or pass the session cookie any other way, and never ask for it.
- `scripts\`: copied from AoC2026 (`locus.ps1`, `drafts.ps1`, `timings.ps1`, `baseline.ps1`, `py.ps1`,
  `rs.ps1`, ...), plus `check-answer.ps1`. Logs, `drafts.csv`/`DRAFTS.md`, `timings.csv`/`TIMINGS.md`
  and `baseline.csv`/`COMPARISON.md` work as there.

## Solving a day

Follow AoC2026's CLAUDE.md "Solving a day" with these changes:

0. `.\scripts\locus.ps1 start <day>` first. Then `.\scripts\fetch-input.ps1 <day>` and
   `.\scripts\fetch-input.ps1 <day> -Puzzle -Part 1` (the page shows both parts, since they were solved;
   `-Part 1` keeps part 1 only). Start the Python and Rust baseline sessions with the brief in BASELINE.md.
1-3. As in AoC2026: read `..\locus\spec\REFERENCE.md` and `STDLIB.md`, `new`, example tests first.
4. `test`, then `run`, through `scripts\locus.ps1`. Check each answer with `check-answer.ps1` instead of
   asking the user. When part 1 is right, run `.\scripts\fetch-input.ps1 <day> -Puzzle` (both parts) and
   tell each baseline its part 1 verdict once it reports, as BASELINE.md says.
5-6. Language changes as in AoC2026: in `..\locus`, both implementations, committed there first, with the
   friction logged in `..\locus\PLAN.md` under a "2025 day N" entry. Conformance runs pass `-Extra
   ..\AoC2026\locus, ..\AoC2025\locus`, so a change keeps both years' solutions passing.
7. Timings with both binaries, `drafts.ps1`, then `baseline.ps1` once both baselines committed.
8. Reflect as in AoC2026, with the user's Python as a fourth solution. Report ranked changes to the user
   and implement only what they pick, each change bigger than a few tool calls in its own fresh session
   in `..\locus` (AoC2026 step 8).

Commit messages name the year's day: `2025 day 3: part 1`. Commit after each part, but push only once
per day, after step 7's commit, as its own command: a bare `git push` from this folder, never chained after
`git commit` or with `-C`, since only that form can run without the user's approval.
