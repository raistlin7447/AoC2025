# Counts a solution's size for BASELINE.md: the non-whitespace characters left once comments, doc
# strings, the example input and the tests are taken out, so layout and indentation style do not count.
#   python -I scripts\size.py <file.loc|file.py|file.rs>...    prints "<chars> <file>" per file
#   python -I scripts\size.py --show <file>                    prints the text that is counted
# Locus: `//` comments, `why` lines, `test` clauses and blocks, and consts whose name holds "example".
# Python: comments, docstrings, top-level test* functions and classes, and names holding "example".
# Rust: comments (doc comments too), #[cfg(test)] and #[test] items, consts holding "example", and the
# template's `fn main() { aoc::run(part1, part2); }`.
import ast
import io
import re
import sys
import tokenize

SHOW = False


def count(text, drop):
    """Non-whitespace characters of text outside the (start, end) offsets in drop."""
    keep = bytearray(b"\x01") * len(text)
    for start, end in drop:
        keep[start:end] = bytes(end - start)
    if SHOW:
        kept = "".join(c for i, c in enumerate(text) if keep[i])
        print("\n".join(line for line in kept.splitlines() if line.strip()))
    return sum(1 for i, c in enumerate(text) if keep[i] and not c.isspace())


def offsets(text):
    """Offset of the start of each line, 1-based like ast and tokenize."""
    starts = [0, 0]
    for line in text.splitlines(keepends=True):
        starts.append(starts[-1] + len(line))
    return starts


def python_size(text):
    line_at = offsets(text)
    at = lambda line, col: line_at[line] + col  # noqa: E731
    drop = []
    for tok in tokenize.generate_tokens(io.StringIO(text).readline):
        if tok.type == tokenize.COMMENT:
            drop.append((at(*tok.start), at(*tok.end)))
    tree = ast.parse(text)
    for node in ast.walk(tree):
        body = getattr(node, "body", None)
        if isinstance(body, list) and body and isinstance(body[0], ast.Expr) \
                and isinstance(body[0].value, ast.Constant) and isinstance(body[0].value.value, str):
            doc = body[0]
            drop.append((at(doc.lineno, doc.col_offset), at(doc.end_lineno, doc.end_col_offset)))
    for node in tree.body:
        first = min([node.lineno] + [d.lineno for d in getattr(node, "decorator_list", [])])
        whole = (line_at[first], at(node.end_lineno, node.end_col_offset))
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)) \
                and node.name.lower().startswith("test"):
            drop.append(whole)
        elif isinstance(node, (ast.Assign, ast.AnnAssign)):
            targets = node.targets if isinstance(node, ast.Assign) else [node.target]
            if all(isinstance(t, ast.Name) and "example" in t.id.lower() for t in targets):
                drop.append(whole)
    return count(text, drop)


def scan_c_like(text, triple_quotes):
    """Comment spans, and string spans, of Rust or Locus source."""
    comments, strings = [], []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
            comments.append((i, j))
            i = j
        elif text.startswith("/*", i) and not triple_quotes:
            depth, j = 1, i + 2
            while j < n and depth:
                if text.startswith("/*", j):
                    depth, j = depth + 1, j + 2
                elif text.startswith("*/", j):
                    depth, j = depth - 1, j + 2
                else:
                    j += 1
            comments.append((i, j))
            i = j
        elif triple_quotes and text.startswith('"""', i):
            j = text.find('"""', i + 3)
            j = n if j < 0 else j + 3
            strings.append((i, j))
            i = j
        elif not triple_quotes and re.match(r'b?r(#*)"', text[i:i + 300]) \
                and (i == 0 or not (text[i - 1].isalnum() or text[i - 1] == "_")):
            m = re.match(r'b?r(#*)"', text[i:])
            close = '"' + m.group(1)
            j = text.find(close, i + m.end())
            j = n if j < 0 else j + len(close)
            strings.append((i, j))
            i = j
        elif c == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            strings.append((i, j + 1))
            i = j + 1
        elif c == "'" and not triple_quotes and re.match(r"'(\\.[^']*|[^\\'])'", text[i:i + 12]):
            j = i + re.match(r"'(\\.[^']*|[^\\'])'", text[i:]).end()
            strings.append((i, j))
            i = j
        else:
            i += 1
    return comments, strings


def inside(pos, spans):
    return any(s <= pos < e for s, e in spans)


def rust_size(text):
    comments, strings = scan_c_like(text, triple_quotes=False)
    skip = comments + strings
    drop = list(comments)
    for m in re.finditer(r"#\[(cfg\(test\)|test)\]", text):
        if inside(m.start(), skip):
            continue
        # The item after the attribute: up to its matching closing brace, or a `;` for a bodyless one.
        depth, j = 0, m.end()
        while j < len(text):
            if inside(j, skip):
                j += 1
                continue
            if text[j] == "{":
                depth += 1
            elif text[j] == "}":
                depth -= 1
                if depth == 0:
                    j += 1
                    break
            elif text[j] == ";" and depth == 0:
                j += 1
                break
            j += 1
        drop.append((m.start(), j))
    # The fixed `main` the template gives every day, which Python and Locus have no counterpart for.
    for m in re.finditer(r"\bfn\s+main\s*\(\s*\)\s*\{\s*aoc::run\(\s*part1\s*,\s*part2\s*\)\s*;?\s*\}", text):
        drop.append((m.start(), m.end()))
    for m in re.finditer(r"\b(pub\s+)?(const|static)\s+(\w+)", text):
        if "example" in m.group(3).lower() and not inside(m.start(), skip):
            j = m.end()
            while j < len(text) and (text[j] != ";" or inside(j, skip)):
                j += 1
            drop.append((m.start(), j + 1))
    return count(text, drop)


def locus_size(text):
    comments, strings = scan_c_like(text, triple_quotes=True)
    skip = comments + strings
    drop = list(comments)
    line_at = offsets(text)
    lines = text.splitlines(keepends=True)
    k = 0
    while k < len(lines):
        line = lines[k]
        start = line_at[k + 1]
        if inside(start, strings):
            k += 1
            continue
        top_test = re.match(r"test\s+(\w+)\s*$", line)
        example = re.match(r"const\s+(\w*example\w*)\b", line, re.IGNORECASE)
        if top_test:
            end = k
            while end < len(lines) and not re.match(rf"end\s+{top_test.group(1)}\b", lines[end]):
                end += 1
            drop.append((start, line_at[min(end, len(lines) - 1) + 2]))
            k = end + 1
            continue
        if example:
            # Up to the end of the line where the value's literal (often a """ block) ends.
            j = start + len(line.rstrip("\n"))
            for s, e in strings:
                if start <= s < j:
                    j = max(j, e)
            drop.append((start, j))
        elif re.match(r"\s+(test|why)\s", line):
            j = start + len(line)
            for s, e in strings:
                if start <= s < j:
                    j = max(j, e)
            drop.append((start, j))
        k += 1
    return count(text, drop)


def size(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    if path.endswith(".py"):
        return python_size(text)
    if path.endswith(".rs"):
        return rust_size(text)
    if path.endswith(".loc"):
        return locus_size(text)
    raise SystemExit(f"no size rule for {path}")


if __name__ == "__main__":
    SHOW = "--show" in sys.argv
    for p in [a for a in sys.argv[1:] if a != "--show"]:
        print(size(p), p)
