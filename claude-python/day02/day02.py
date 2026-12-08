"""Advent of Code 2025 day 2."""

EXAMPLE = """\
11-22,95-115,998-1012,1188511880-1188511890,222220-222224,\
1698522-1698528,446443-446449,38593856-38593862,565653-565659,\
824824821-824824827,2121212118-2121212124
"""


def parse(text: str) -> list[tuple[int, int]]:
    ranges = []
    for part in text.replace("\n", "").split(","):
        if part:
            lo, hi = part.split("-")
            ranges.append((int(lo), int(hi)))
    return ranges


def repeated_ids(lo: int, hi: int, any_count: bool) -> set[int]:
    """IDs in [lo, hi] made of a digit block repeated twice (or, with any_count, two or more times)."""
    found = set()
    for length in range(len(str(lo)), len(str(hi)) + 1):
        for reps in range(2, length + 1) if any_count else [2]:
            if length % reps:
                continue
            k = length // reps
            # A k-digit block h repeated reps times is h * 0..010..01 (reps ones, k digits apart).
            mult = (10**length - 1) // (10**k - 1)
            first = max(10 ** (k - 1), -(-lo // mult))
            last = min(10**k - 1, hi // mult)
            found.update(h * mult for h in range(first, last + 1))
    return found


def part1(text: str) -> int:
    return sum(sum(repeated_ids(lo, hi, False)) for lo, hi in parse(text))


def part2(text: str) -> int:
    return sum(sum(repeated_ids(lo, hi, True)) for lo, hi in parse(text))


def test_part1_example():
    assert part1(EXAMPLE) == 1227775554


def test_part2_example():
    assert part2(EXAMPLE) == 4174379265
