# Runs a Python baseline solution the way `locus` runs a Locus one; used by scripts\py.ps1 with `python -I`.
#   python -I scripts\py_harness.py test <dayNN.py> <log>
#   python -I scripts\py_harness.py run <dayNN.py> <input.txt> <part: 0 for both> <log>
# The solution defines part1(text) and part2(text), taking the input file's whole text, and test_*
# functions that assert the example answers. `test` runs every test_* function in source order and
# prints `ok   name (ms)` or `FAIL name (ms)` with the difference; `run` prints `part1: answer   (ms)`,
# timing each call (parsing included) as `locus run` does. A syntax error, a failing test or an exception
# is appended to the log as the Locus toolchain logs its own (..\locus\spec\CLI.md, "Event log").
import ast
import json
import linecache
import sys
import time
import traceback
import types
from datetime import datetime, timezone


def log_event(log, **fields):
    fields["ts"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    with open(log, "a", encoding="utf-8") as f:
        f.write(json.dumps(fields) + "\n")


def print_exc(e):
    """The traceback as Python prints it, from the solution's first frame (the harness's are left out)."""
    tb = e.__traceback__
    while tb is not None and tb.tb_frame.f_code.co_filename == __file__:
        tb = tb.tb_next
    sys.stdout.write("".join(traceback.format_exception(type(e), e, tb)))


def load(path, log, cmd):
    """Compiles and executes the solution as a module; None after a logged error."""
    with open(path, encoding="utf-8") as f:
        source = f.read()
    try:
        code = compile(source, path, "exec")
    except SyntaxError as e:
        sys.stdout.write("".join(traceback.format_exception_only(e)))
        log_event(log, kind="diagnostic", cmd=cmd, file=path, code=type(e).__name__, message=e.msg,
                  span={"line": e.lineno, "col": e.offset})
        return None
    module = types.ModuleType("solution")  # not "__main__", so a runner at the bottom stays off
    module.__file__ = path
    sys.modules["solution"] = module
    try:
        exec(code, module.__dict__)
    except Exception as e:
        print_exc(e)
        log_event(log, kind="error", cmd=cmd, file=path, code=type(e).__name__, message=str(e))
        return None
    return module


def explain_assert(tb, path):
    """For a bare `assert a == b` in the solution, the two sides' values, like Locus and assert_eq! show."""
    frame, line = None, None
    for f, n in traceback.walk_tb(tb):
        if f.f_code.co_filename == path:
            frame, line = f, n
    if frame is None:
        return []
    text = linecache.getline(path, line).strip()
    try:
        node = ast.parse(text).body[0]
    except SyntaxError:
        return []
    if not (isinstance(node, ast.Assert) and node.msg is None and isinstance(node.test, ast.Compare)
            and len(node.test.ops) == 1 and isinstance(node.test.ops[0], ast.Eq)):
        return []
    try:
        left = eval(ast.unparse(node.test.left), frame.f_globals, frame.f_locals)
        right = eval(ast.unparse(node.test.comparators[0]), frame.f_globals, frame.f_locals)
    except Exception:
        return []
    return [f"  left:  {left!r}", f"  right: {right!r}"]


def run_tests(path, log):
    module = load(path, log, "test")
    if module is None:
        return 1
    tests = [(name, fn) for name, fn in vars(module).items()
             if name.startswith("test") and isinstance(fn, types.FunctionType) and fn.__module__ == "solution"]
    passed = failed = 0
    for name, fn in tests:
        shown = name[5:] if name.startswith("test_") else name
        start = time.perf_counter()
        try:
            fn()
        except AssertionError as e:
            ms = (time.perf_counter() - start) * 1000
            failed += 1
            print(f"FAIL {shown} ({ms:.3f} ms)")
            detail = [f"  {e}"] if str(e) else explain_assert(e.__traceback__, path)
            print("\n".join(detail) if detail else "".join(traceback.format_tb(e.__traceback__)[-1:]).rstrip())
            log_event(log, kind="test", cmd="test", file=path, test=shown, status="fail", code="AssertionError",
                      message="\n".join(detail).strip())
        except Exception as e:
            ms = (time.perf_counter() - start) * 1000
            failed += 1
            print(f"ERROR {shown} ({ms:.3f} ms)")
            print_exc(e)
            log_event(log, kind="test", cmd="test", file=path, test=shown, status="error", code=type(e).__name__,
                      message=str(e))
        else:
            ms = (time.perf_counter() - start) * 1000
            passed += 1
            print(f"ok   {shown} ({ms:.3f} ms)")
    print(f"{path}: {passed} passed, {failed} failed")
    return 1 if failed else 0


def run_parts(path, input_path, only, log):
    module = load(path, log, "run")
    if module is None:
        return 1
    with open(input_path, encoding="utf-8") as f:
        text = f.read()
    for part in (1, 2):
        solve = getattr(module, f"part{part}", None)
        if solve is None or only not in (0, part):
            continue
        start = time.perf_counter()
        try:
            answer = solve(text)
        except Exception as e:
            print_exc(e)
            log_event(log, kind="error", cmd="run", file=path, code=type(e).__name__, message=str(e),
                      **{"def": f"part{part}"})
            return 1
        ms = (time.perf_counter() - start) * 1000
        print(f"part{part}: {answer}   ({ms:.3f} ms)", flush=True)
    return 0


def main():
    cmd = sys.argv[1]
    if cmd == "test":
        return run_tests(sys.argv[2], sys.argv[3])
    if cmd == "run":
        return run_parts(sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5])
    print(f"unknown command {cmd}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
