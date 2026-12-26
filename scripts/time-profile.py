"""Totals CPU time per Moneta function from an exported Time Profiler table. Used by time-profile.sh."""
import collections
import sys
import xml.etree.ElementTree as ElementTree

SHOWN = 25
root = ElementTree.parse(sys.argv[1]).getroot()
# The export writes a value once with an id and later refers to it.
by_id = {element.get("id"): element for element in root.iter() if element.get("id")}


def resolved(element):
    return by_id[element.get("ref")] if element is not None and element.get("ref") else element


def functions(backtrace):
    names = set()
    for frame in map(resolved, backtrace.iter("frame")):
        binary = resolved(frame.find("binary"))
        if binary is not None and binary.get("name", "").startswith("Moneta"):
            names.add(frame.get("name"))
    # Compiler-made wrappers repeat the function they wrap.
    return {name for name in names if "thunk" not in name and "witness" not in name and "partial apply" not in name}


totals = collections.Counter()
per_thread = {"all threads": collections.Counter(), "main thread": collections.Counter()}
for row in root.iter("row"):
    cells = {resolved(cell).tag: resolved(cell) for cell in row}
    thread = cells["thread"].get("fmt")
    if "(Moneta, pid" not in thread:
        continue
    weight = int(cells["weight"].text)
    is_main = thread.startswith("Main Thread")
    totals["all threads"] += weight
    totals["main thread"] += weight if is_main else 0
    backtrace = cells.get("tagged-backtrace", cells.get("backtrace"))
    if backtrace is None:
        continue
    inner = resolved(backtrace.find("backtrace"))
    for name in functions(inner if inner is not None else backtrace):
        per_thread["all threads"][name] += weight
        if is_main:
            per_thread["main thread"][name] += weight

for thread, counter in per_thread.items():
    print(f"\n{thread}: {totals[thread] / 1e6:.0f} ms on the CPU. Time inside a function and what it calls:")
    for name, weight in counter.most_common(SHOWN):
        print(f"{weight / 1e6:8.0f} ms  {name[:110]}")
