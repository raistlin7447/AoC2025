# Timings

Median of several runs per day, measured with `scripts\timings.ps1` and written there; do not edit by hand.
Part times are the time spent inside `part1` / `part2` on the real input. "Whole run" is the full
`locus run` process: start-up, compiling the file, reading the input and both parts.

Machine: 13th Gen Intel(R) Core(TM) i5-13600K.

Default mode has contracts and runtime type checks on. Release mode is `locus run --release`, with
both off. The gap between them is what the checks cost.

| Day | Part 1 | Part 2 | Whole run | Part 1 (release) | Part 2 (release) | Implementation | Measured |
| ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| 1 | 0.59 ms | 0.63 ms | 10 ms | 0.59 ms | 0.64 ms | go 0.1.0 | 2026-12-07 |
| 1 | 0.52 ms | 0.53 ms | 7.30 ms | 0.50 ms | 0.52 ms | rust 0.1.0 | 2026-12-07 |
