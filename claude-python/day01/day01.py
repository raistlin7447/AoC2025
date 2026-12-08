"""Advent of Code 2025 day 1."""

EXAMPLE = """\
L68
L30
R48
L5
R60
L55
L1
L99
R14
L82
"""


def rotations(text: str) -> list[int]:
    """Signed distances: left is negative, right positive."""
    return [(-1 if line[0] == "L" else 1) * int(line[1:]) for line in text.split()]


def part1(text: str) -> int:
    dial, zeros = 50, 0
    for step in rotations(text):
        dial = (dial + step) % 100
        zeros += dial == 0
    return zeros


def part2(text: str) -> int:
    # Track the unwrapped position; a click lands on 0 at every multiple of 100 passed over.
    pos, zeros = 50, 0
    for step in rotations(text):
        if step > 0:
            zeros += (pos + step) // 100 - pos // 100  # multiples in (pos, pos+step]
        else:
            zeros += (pos - 1) // 100 - (pos + step - 1) // 100  # multiples in [pos+step, pos-1]
        pos += step
    return zeros


def test_part1_example():
    assert part1(EXAMPLE) == 3


def test_part2_example():
    assert part2(EXAMPLE) == 6
    assert part2("R1000") == 10
