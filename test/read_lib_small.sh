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

# lib NAME: a library with the cells on stdin
lib() {
    { echo "library ($1) { time_unit : \"1ps\"; capacitive_load_unit (1, ff); nom_voltage : 1;"
      echo "lu_table_template (t) { variable_1 : input_net_transition;"
      echo "variable_2 : total_output_net_capacitance; index_1 (\"1, 2\"); index_2 (\"0, 1, 2\"); }"
      cat
      echo "}"; } > "$TMP/$1.lib"
}

{ cell INV "!A" A; cell BUF "A" A; } | lib invbuf
{ echo 'default_wire_load : "W"; wire_load ("W") { capacitance : 1; slope : 1; }'
  cell NAND2 "!(A*B)" A B; cell NOR2 "!(A+B)" A B; cell AOI21 "!((A*B)+C)" A B C; } | lib gates
{ cell INV "!A" A; cell BUF "A" A; cell NAND2 "!(A*B)" A B; } | lib full
{ cell TIEH 1; cell TIEL 0; } | lib ties
echo 'cell (DFF) { ff (IQ, IQN) { clocked_on : "C"; next_state : "D"; }
      pin (C) { direction : input; } pin (D) { direction : input; }
      pin (Q) { direction : output; function : "IQ"; } }' | lib flops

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

# run COMMANDS: sets out, and fails if ABC crashed. ABC exits 0 when a command fails, so the files
# that a case checks must not be left over from an earlier one.
run() {
    local status=0
    rm -f "$TMP/out.v" "$TMP/w.lib"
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

# "invbuf" and "full" have the same inverter and buffer
for order in "gates invbuf flops ties" "invbuf gates flops ties" "flops ties invbuf gates" \
             "ties flops gates invbuf" "invbuf full"; do
    maps "$order" "$(read_libs $order)"
done

for small in invbuf flops ties; do
    stops "only $small" "$(read_libs $small)" "library is not available"
done
stops "no inverter" "$(read_libs gates) read_lib -m -X INV $TMP/invbuf.lib;" \
    "cannot find inverter gate"

# "&nf" maps a copy of a network with boxes, and must leave the network whole when it stops
out=$(printf '%s\n' "read_lib $TMP/gates.lib" "read_lib -m -X INV $TMP/invbuf.lib" \
    "&r $(dirname "$0")/box_choices.xaig" "&nf" "&ps" | "$ABC" 2>&1) || fail "no inverter, boxes: crashed"
echo "$out" | grep -q "box = 1" || { echo "$out" >&2; fail "no inverter, boxes: lost the boxes"; }
echo "PASS: no inverter, boxes"

# cells COMMANDS: the cells of the library that these commands leave
cells() { run "$1 write_lib $TMP/w.lib"; grep -o "cell([A-Z0-9]*)" "$TMP/w.lib" | sort | tr -d '\n'; }

# without -m a file starts over, so nothing before it may be merged into the next one
want=$(cells "$(read_libs gates ties)")
[ "$(cells "read_lib $TMP/invbuf.lib; $(read_libs gates ties)")" = "$want" ] || fail "small file, starting over"
[ "$(cells "$(read_libs gates invbuf) $(read_libs ties gates)")" = "$want" ] || fail "full library, starting over"
run "$(read_libs gates) write_scl $TMP/gates.scl"
[ "$(cells "$(read_libs invbuf) read_scl $TMP/gates.scl; read_lib -m $TMP/ties.lib;")" = "$want" ] || fail "read_scl, starting over"
echo "PASS: starting over"

# a small file must not hide the wire loads of the first full one
for order in "flops gates invbuf" "invbuf gates" "ties gates invbuf"; do
    run "$(read_libs $order) write_lib $TMP/w.lib"
    grep -q 'default_wire_load : "W"' "$TMP/w.lib" || fail "wire loads lost: $order"
done
echo "PASS: wire loads"

echo "All regression tests passed."
