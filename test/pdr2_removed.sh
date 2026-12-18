#!/usr/bin/env bash
# Regression test for proving without PDR2, which this fork removes together with GipSAT.
# pdr2_removed.aig has three 8-bit counters, each with its own enable, that wrap at 150, 151
# and 152. Its output is 1 when a counter is all ones: unreachable, but only an inductive
# invariant proves it.

set -eu

ABC=${ABC:-./abc}
HERE=$(dirname "$0")
AIG="$HERE/pdr2_removed.aig"

fail() { echo "FAIL: $1" >&2; exit 1; }

# Ground truth: PDR proves the property.
out=$("$ABC" -q "read_aiger $AIG; pdr" 2>&1) || true
echo "$out" | grep -q "Property proved" || { echo "$out" >&2; fail "pdr did not prove the property"; }
echo "PASS: pdr proves the property"

# The PDR2 commands must refuse to run, not report an undecided result.
for cmd in "pdr2" "&pdr"; do
    out=$("$ABC" -q "$cmd" 2>&1) || true
    echo "$out" | grep -q "not available in this build" || { echo "$out" >&2; fail "$cmd did not report that it is unavailable"; }
done
echo "PASS: pdr2 and &pdr report that they are unavailable"

# &super_prove must still prove the property, with PDR in place of its PDR2 engines.
out=$("$ABC" -q "&read $AIG; &super_prove" 2>&1) || true
echo "$out" | grep -q "is UNSATISFIABLE" || { echo "$out" >&2; fail "&super_prove did not prove the property"; }
echo "PASS: &super_prove proves the property ($(echo "$out" | grep -oE 'solved by [a-z0-9-]+' | tail -1))"

# &gla -q must still prove its abstraction, with PDR in place of PDR2.
out=$("$ABC" -q "&read $AIG; &gla -q -T 60" 2>&1) || true
echo "$out" | grep -q "proved abstraction" || { echo "$out" >&2; fail "&gla -q did not prove the abstraction"; }
echo "PASS: &gla -q proves the abstraction"

echo "All regression tests passed."
