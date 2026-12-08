//! The runner every day's binary calls from `main`: it reads the input file named on the command line,
//! calls each part with its whole text, and prints `part1: <answer>   (<ms> ms)`, timing each call
//! (parsing included) the way `locus run` times Locus's parts. `scripts\rs.ps1 run` passes the input.
//!
//! Usage: `dayNN <input.txt> [part]`.

use std::fmt::Display;
use std::time::Instant;

pub fn run<A: Display, B: Display>(part1: impl Fn(&str) -> A, part2: impl Fn(&str) -> B) {
    let mut args = std::env::args().skip(1);
    let path = args.next().expect("usage: dayNN <input.txt> [part]");
    let only: u32 = args.next().map_or(0, |p| p.parse().expect("part must be 1 or 2"));
    let input = std::fs::read_to_string(&path).unwrap_or_else(|e| panic!("cannot read {path}: {e}"));
    if only != 2 {
        report(1, || part1(&input));
    }
    if only != 1 {
        report(2, || part2(&input));
    }
}

fn report<T: Display>(part: u32, solve: impl FnOnce() -> T) {
    let start = Instant::now();
    let answer = solve();
    let ms = start.elapsed().as_secs_f64() * 1000.0;
    println!("part{part}: {answer}   ({ms:.3} ms)");
}
