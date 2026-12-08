# Times one part of another person's Python solution the way `locus run` times ours: parsing the input
# and solving, inside one fresh process. Used by scripts\references.ps1; run with `python -I`.
#   python -I scripts\ref_harness.py <solution.py> <input.txt> <part>
# The solution must define read_file(path), part1(data) and part2(data). Prints {"answer", "ms"} JSON.
import json
import sys
import time
import types

source, input_path, part = sys.argv[1], sys.argv[2], sys.argv[3]
with open(source, encoding="utf-8") as f:
    code = compile(f.read(), source, "exec")
module = types.ModuleType("reference")  # not "__main__", so the file's own runner stays off
exec(code, module.__dict__)
solve = getattr(module, "part" + part)
start = time.perf_counter()
answer = solve(module.read_file(input_path))
ms = (time.perf_counter() - start) * 1000
print(json.dumps({"answer": str(answer), "ms": ms}))
