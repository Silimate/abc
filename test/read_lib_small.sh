#!/usr/bin/env bash
# Regression test for "read_lib" dropping a Liberty file with fewer than 3 cell classes.
# "read_lib a; read_lib -m b; ..." used to drop such a file when nothing was loaded yet, so an
# inverter in it was lost and "map" left plain wires in place of the inverters. The result must not
# depend on the order of the files, and a mapper without an inverter must stop with an error.

set -eu

ABC=${ABC:-./abc}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $1" >&2; exit 1; }

# table NAME: a delay table, with the 3 loads that a slope needs
table() { echo "$1 (t) { values (\"1, 2, 3\", \"2, 3, 4\"); }"; }

# cell NAME FUNCTION INPUT..: a combinational cell, with delays
cell() {
    local name=$1 func=$2 pin; shift 2
    echo "cell ($name) { area : $#;"
    for pin in "$@"; do echo "pin ($pin) { direction : input; capacitance : 1; }"; done
    echo "pin (Y) { direction : output; max_capacitance : 100; function : \"$func\";"
    for pin in "$@"; do
        echo "timing () { related_pin : \"$pin\"; timing_sense : non_unate;"
        table cell_rise; table cell_fall; table rise_transition; table fall_transition
        echo "}"
    done
    echo "} }"
}

# lib FILE: a library with the cells on stdin
lib() {
    { echo "library ($1) { time_unit : \"1ps\"; capacitive_load_unit (1, ff); nom_voltage : 1;"
      echo "lu_table_template (t) { variable_1 : input_net_transition;"
      echo "variable_2 : total_output_net_capacitance; index_1 (\"1, 2\"); index_2 (\"0, 1, 2\"); }"
      cat
      echo "}"; } > "$TMP/$1.lib"
}

{ cell INV "!A" A; cell BUF "A" A; } | lib invbuf
{ cell NAND2 "!(A*B)" A B; cell NOR2 "!(A+B)" A B; cell AOI21 "!((A*B)+C)" A B C; } | lib gates
echo 'cell (DFF) { ff (IQ, IQN) { clocked_on : "C"; next_state : "D"; }
      pin (C) { direction : input; } pin (D) { direction : input; }
      pin (Q) { direction : output; function : "IQ"; } }' | lib flops
{ cat "$TMP/invbuf.lib" | sed '1,3d;$d'; cat "$TMP/gates.lib" | sed '1,3d;$d'; } | lib all

# a & !b & !c needs an inverter with these cells
cat > "$TMP/in.blif" <<'BLIF'
.model top
.inputs a b c
.outputs y z
.names a b c y
100 1
.names a z
0 1
.end
BLIF

# read LIB..: the commands that merge these libraries, in this order
read_libs() {
    local l merge=""
    for l in "$@"; do echo -n "read_lib $merge $TMP/$l.lib; "; merge="-m"; done
}

MAPPERS=("map" "amap" "&get -n; &nf; &put")

# run COMMANDS: sets out, and fails if ABC crashed
run() {
    local status=0
    out=$("$ABC" -q "$1" 2>&1) || status=$?
    [ "$status" -lt 128 ] || { echo "$out" >&2; fail "crashed ($status): $1"; }
}

# maps LABEL COMMANDS: each mapper gives a netlist equal to the input
maps() {
    local m
    for m in "${MAPPERS[@]}"; do
        run "$2 read_blif $TMP/in.blif; strash; $m; write_verilog $TMP/out.v; cec $TMP/in.blif"
        echo "$out" | grep -q "Networks are equivalent" || { echo "$out" >&2; fail "$1: $m"; }
        grep -q "INV" "$TMP/out.v" || fail "$1: $m used no inverter"
    done
    echo "PASS: $1"
}

# stops LABEL COMMANDS MESSAGE: each mapper stops with this message
stops() {
    local m
    for m in "${MAPPERS[@]}"; do
        run "$2 read_blif $TMP/in.blif; strash; $m; echo MAPPED"
        ! echo "$out" | grep -q "^MAPPED" || { echo "$out" >&2; fail "$1: $m did not stop"; }
        echo "$out" | grep -qi "$3" || { echo "$out" >&2; fail "$1: $m gave no reason"; }
    done
    echo "PASS: $1"
}

for order in "gates invbuf flops" "invbuf gates flops" "flops invbuf gates" "invbuf flops gates"; do
    maps "read_lib -m: $order" "$(read_libs $order)"
    maps "write_scl, read_scl: $order" "$(read_libs $order) write_scl $TMP/m.scl; read_scl $TMP/m.scl;"
done

stops "no inverter" "read_lib -X INV $TMP/all.lib;" "cannot find inverter gate"
for small in invbuf flops; do
    stops "only $small" "$(read_libs $small)" "library is not available"
    stops "only $small, read_scl" "$(read_libs $small) write_scl $TMP/m.scl; read_scl $TMP/m.scl;" \
        "library is not available"
    # the gates of the library it replaces must not stay
    stops "only $small, after a full library" "$(read_libs all) $(read_libs $small)" \
        "library is not available"
done

echo "All regression tests passed."
