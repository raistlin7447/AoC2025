//! Advent of Code 2025 day 2.

use std::collections::HashSet;

/// The ranges as inclusive (first, last) pairs.
fn parse(input: &str) -> Vec<(u64, u64)> {
    input
        .split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(|s| {
            let (a, b) = s.split_once('-').expect("range has a dash");
            (a.parse().unwrap(), b.parse().unwrap())
        })
        .collect()
}

/// Sum of the IDs in [lo, hi] made of a `k`-digit block written twice.
/// Such IDs are x * (10^k + 1) for k-digit x.
fn doubled_sum(lo: u64, hi: u64, k: u32) -> u64 {
    let mult = 10u64.pow(k) + 1;
    let xmin = 10u64.pow(k - 1).max(lo.div_ceil(mult));
    let xmax = (10u64.pow(k) - 1).min(hi / mult);
    if xmin > xmax {
        return 0;
    }
    (xmin + xmax) * (xmax - xmin + 1) / 2 * mult
}

fn part1(input: &str) -> u64 {
    parse(input)
        .into_iter()
        .map(|(lo, hi)| (1..=10).map(|k| doubled_sum(lo, hi, k)).sum::<u64>())
        .sum()
}

fn digits(n: u64) -> u32 {
    n.checked_ilog10().unwrap_or(0) + 1
}

/// Every ID in [lo, hi] made of a block repeated at least twice, without duplicates
/// (222222 is 2 x3, 22 x3 and 222 x2).
fn repeated_ids(lo: u64, hi: u64) -> HashSet<u64> {
    let mut ids = HashSet::new();
    for len in digits(lo)..=digits(hi) {
        for k in (1..len).filter(|k| len % k == 0) {
            // x repeated len/k times is x * mult.
            let mult: u64 = (0..len / k).map(|i| 10u64.pow(i * k)).sum();
            let xmin = 10u64.pow(k - 1).max(lo.div_ceil(mult));
            let xmax = (10u64.pow(k) - 1).min(hi / mult);
            ids.extend((xmin..=xmax).map(|x| x * mult));
        }
    }
    ids
}

fn part2(input: &str) -> u64 {
    parse(input)
        .into_iter()
        .map(|(lo, hi)| repeated_ids(lo, hi).into_iter().sum::<u64>())
        .sum()
}

fn main() {
    aoc::run(part1, part2);
}

#[cfg(test)]
mod tests {
    use super::*;

    const EXAMPLE: &str = "11-22,95-115,998-1012,1188511880-1188511890,222220-222224,
1698522-1698528,446443-446449,38593856-38593862,565653-565659,
824824821-824824827,2121212118-2121212124";

    #[test]
    fn part1_example() {
        assert_eq!(part1(EXAMPLE), 1227775554);
    }

    #[test]
    fn part2_example() {
        assert_eq!(part2(EXAMPLE), 4174379265);
    }
}
