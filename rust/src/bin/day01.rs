//! Advent of Code 2025 day 1.

/// The signed distance of each rotation: left is negative, right positive.
fn rotations(input: &str) -> impl Iterator<Item = i64> + '_ {
    input.lines().filter(|l| !l.is_empty()).map(|line| {
        let (dir, dist) = line.split_at(1);
        let dist: i64 = dist.parse().expect("distance");
        match dir {
            "L" => -dist,
            "R" => dist,
            _ => panic!("bad direction {dir}"),
        }
    })
}

fn part1(input: &str) -> usize {
    let mut pos = 50;
    rotations(input)
        .filter(|&delta| {
            pos = (pos + delta).rem_euclid(100);
            pos == 0
        })
        .count()
}

fn part2(input: &str) -> i64 {
    let mut pos = 50;
    let mut zeros = 0;
    for delta in rotations(input) {
        // On a dial mirrored so the turn goes up, each multiple of 100 reached is a click on 0.
        let start = if delta >= 0 { pos } else { (100 - pos) % 100 };
        zeros += (start + delta.abs()) / 100;
        pos = (pos + delta).rem_euclid(100);
    }
    zeros
}

fn main() {
    aoc::run(part1, part2);
}

#[cfg(test)]
mod tests {
    use super::*;

    const EXAMPLE: &str = "L68
L30
R48
L5
R60
L55
L1
L99
R14
L82
";

    #[test]
    fn part1_example() {
        assert_eq!(part1(EXAMPLE), 3);
    }

    #[test]
    fn part2_example() {
        assert_eq!(part2(EXAMPLE), 6);
        assert_eq!(part2("R1000"), 10);
        assert_eq!(part2("L50\nL100"), 2);
    }
}
