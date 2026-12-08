# Baselines: Claude in Python and Rust

Each 2025 day is solved three times, by three fresh Claude sessions that follow the same protocol: one in
Locus (the day's session, CLAUDE.md "Solving a day"), one in Python and one in Rust.
`scriptsaseline.ps1` turns their logs and solutions into [COMPARISON.md](COMPARISON.md). This is the
AoC2026 protocol, with answers checked by `scripts\check-answer.ps1` instead of submitted to AoC.

## Layout

- `claude-python\dayNN\dayNN.py`: `part1(text)` and `part2(text)` take the input file's whole text and return the
  answer; `test_part1_example()` / `test_part2_example()` assert the example answers on an `EXAMPLE`
  string. `scripts\py.ps1` runs it with CPython through `scripts\py_harness.py`.
- `rust\`: one Cargo project, standard library only, default release profile. `rust\src\bin\dayNN.rs` has
  `fn part1(input: &str) -> impl Display`, `part2`, `fn main() { aoc::run(part1, part2); }` and a
  `#[cfg(test)] mod tests` with `part1_example` / `part2_example`. `aoc::run` (`rust\src\lib.rs`) reads
  the input and times each part. `scripts\rs.ps1` runs `cargo test` (debug, as usual) for the examples and
  `cargo build --release` for the input.
- The input stays where `scripts\fetch-input.ps1` puts it, `locus\dayNN\dayNN_input.txt`; the wrappers read
  it from there, so a baseline session never opens `locus\`.
- `puzzles\dayNN.md` (gitignored, as AoC asks that puzzle text is not republished): the puzzle text, which
  the day's session saves for the baseline sessions to read.
- Logs, all gitignored: `.locus-log.jsonl`, `.py-log.jsonl`, `.rs-log.jsonl`. Each holds `start` events,
  one `call` event per command (tests passed, answers printed) and every compile error, failing test and
  runtime error (`scripts\toolchain-log.ps1`).

## The protocol, for every language

The same model and effort for all three sessions; each a fresh session that sees no other's code.

1. First command, before reading the puzzle: `.\scripts\<tool>.ps1 start <day>` (`locus`, `py` or `rs`).
2. Read the puzzle, then `.\scripts\<tool>.ps1 new <day>`.
3. Paste the example and write the `part1_example` test with the expected answer before solving, and
   before the first test run (the template's placeholder test passes on an empty example).
4. `test` until the example passes, then `run` for the answer on the real input. Every compile, test or run
   goes through the wrapper script, never the compiler or interpreter directly, so every attempt counts.
5. Report the part 1 answer and wait. The Locus session checks it with `scripts\check-answer.ps1` and
   tells you whether it is right.
6. When part 2's text arrives, first `.\scripts\<tool>.ps1 start <day> 2`, then read it, add
   `part2_example`, and repeat 4-5.
7. Standard library only. No web search, no other people's solutions, no other session's code for the
   day. Earlier days of your own language are fine.

The answer times end at the first `run` that printed the accepted answer, so tidying the code afterwards
costs nothing; the size is measured on the committed file.

## Running a day with baselines

The day's Locus session (or the user) does this as soon as the puzzle is out:

1. `.\scripts\locus.ps1 start <day>` (the Locus session's own protocol step 1).
2. Save the puzzle text: `.\scripts\fetch-input.ps1 <day> -Puzzle -Part 1` writes `puzzles\dayNN.md` with
   part 1 only (the page shows both parts, since they were solved in 2025).
3. Start two sessions in this folder (no worktree: they write separate files and need the gitignored
   input), fresh context, the same model as the Locus session, each with the brief below. If the user did
   not ask for them in this conversation, propose them as cards for the user to start. Then solve in Locus.
4. When `check-answer.ps1` says the Locus part 1 is right, run `.\scripts\fetch-input.ps1 <day> -Puzzle`
   (both parts). As each baseline reports part 1, check its answer with `check-answer.ps1` and message it
   whether it was right (never the right value or a hint), and that part 2 is in the file.
   A baseline whose part 1 was wrong keeps working on part 1 first.
5. Same for part 2. Once both baselines have the accepted answers and committed, and after
   `.\scripts\timings.ps1 -Day <day>`, run `.\scripts\baseline.ps1 -Day <day>` and commit `baseline.csv`
   and `COMPARISON.md` with the day.
6. Then the day's Locus session reflects on the baselines (CLAUDE.md "Solving a day", step 8): it
   reads their code and numbers and reports ranked improvements to Locus for the user to choose from.
   If another session ran baseline.ps1, it messages the Locus session to start this step.

The final answers are those of the Locus solution (`locus run --release`), which `check-answer.ps1`
confirmed.

### Brief for a baseline session

Fill in the day and the language (Python: `py`, `claude-python\dayNN\dayNN.py`; Rust: `rs`,
`rust\src\bin\dayNN.rs`):

> You are the <Python|Rust> baseline for Advent of Code 2025 day <N>, in this AoC2025 folder.
> Your first command, before reading anything else, is `.\scripts\<py|rs>.ps1 start <N>`. Then read
> BASELINE.md (the protocol; follow it, and ignore CLAUDE.md's "Solving a day", which is for Locus) and
> the puzzle in `puzzles\dayNN.md`. Solve it in idiomatic <Python|Rust> with the standard library, in
> `<file>` created by `.\scripts\<py|rs>.ps1 new <N>`, example tests first, and run everything through
> `.\scripts\<py|rs>.ps1`. Do not open `locus\`, `..\locus`, `python\` (the user's own solutions),
> `.answers\`, the other language's folder, or other people's solutions, and do not search the web.
> Report each part's answer and wait: part 2's text will come in a message, and your first command then
> is `.\scripts\<py|rs>.ps1 start <N> 2`. Never submit answers, and do not run `check-answer.ps1`
> yourself. When told both answers are right, commit only your file (Rust: also `rust\Cargo.lock` if it
> changed) with the message `2025 day <N>: <Python|Rust> baseline`, and do not push.
