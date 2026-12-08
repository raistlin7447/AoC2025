# Timings

Median of several runs per day, measured with `scripts\timings.ps1` and written there; do not edit by hand.
Part times are the time spent inside `part1` / `part2` on the real input. "Whole run" is the full
`locus run` process: start-up, compiling the file, reading the input and both parts.

Machine: 13th Gen Intel(R) Core(TM) i5-13600K.

Default mode has contracts and runtime type checks on. Release mode is `locus run --release`, with
both off. The gap between them is what the checks cost.

| Day | Part 1 | Part 2 | Whole run | Part 1 (release) | Part 2 (release) | Implementation | Measured |
| ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| 1 | 0.44 ms | 0.43 ms | 9.00 ms | 0.43 ms | 0.42 ms | go 0.1.0 | 2026-12-07 |
| 1 | 0.41 ms | 0.39 ms | 6.80 ms | 0.41 ms | 0.39 ms | rust 0.1.0 | 2026-12-07 |
| 2 | 0.16 ms | 0.19 ms | 8.40 ms | 0.16 ms | 0.20 ms | go 0.1.0 | 2026-12-08 |
| 2 | 0.14 ms | 0.16 ms | 6.90 ms | 0.14 ms | 0.16 ms | rust 0.1.0 | 2026-12-08 |
