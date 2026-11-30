#!/bin/bash
# Convert ND-LAr FLOW files (.hdf5) to the ROOT input that PandoraInterface reads (…hdf5_hits.root).
# Same two stages and settings as the Fermilab grid conversion scripts (grid.sh).
#
# Usage (laptop: in a Terminal set up with  source ~/github/DUNE-local/pandora_env.sh;
#        gpvm: see guide 03, "On a gpvm instead"):
#     convert_flow.sh [-j N] FILE1.FLOW.hdf5 [FILE2.FLOW.hdf5 ...]
#   -j N = convert N files at the same time (default 1)
#
# Output: $OUT_DIR/<name>.FLOW.hdf5_hits.root   (default OUT_DIR = ~/dune/data/input)
# Work files and logs: $WORK_DIR                 (default WORK_DIR = ~/dune/data/convert_work)
# LArRecoND checkout: $LARRECOND                 (default ~/dune/pandora/LArRecoND)
# Files whose output already exists are skipped, so it can simply be run again after an interruption.
set -u

# Converter settings:  0 = simulation (not data), 0 = "prompt" hits (as in the grid scripts, grid.sh),
# legacy mode 0 = current samples, keeping the microsecond time stamps (unix_ts_usec).
# (grid.sh uses legacy mode 2, which drops unix_ts_usec.)
IS_DATA=0
HIT_TYPE=0
LEGACY_MODE=0

export LARRECOND="${LARRECOND:-${PANDORA_PROJECT_DIR:-$HOME/dune/pandora}/LArRecoND}"
export OUT_DIR="${OUT_DIR:-$HOME/dune/data/input}"
export WORK_DIR="${WORK_DIR:-$HOME/dune/data/convert_work}"
export IS_DATA HIT_TYPE LEGACY_MODE
JOBS=1
if [ "${1:-}" = "-j" ]; then JOBS="$2"; shift 2; fi

if [ $# -eq 0 ]; then
    echo "Usage: $0 [-j N] FILE1.FLOW.hdf5 [FILE2.FLOW.hdf5 ...]"; exit 1
fi
[ -f "$LARRECOND/ndlarflow/h5_to_root_ndlarflow.py" ] || { echo "LArRecoND converter not found in $LARRECOND (set LARRECOND=...)"; exit 1; }
if ! python -c "import h5flow, uproot" 2>/dev/null; then
    echo "The converter's Python packages aren't available here."
    echo "Run:  source ~/github/DUNE-local/pandora_env.sh   (and see guide 03 if this persists)"; exit 1
fi
command -v root > /dev/null || { echo "ROOT not found: source ~/github/DUNE-local/pandora_env.sh first"; exit 1; }

mkdir -p "$OUT_DIR" "$WORK_DIR"

convert_one() {
    local f="$1" abs name out log num converter
    if [ ! -f "$f" ]; then echo "SKIPPED (no such file): $f"; return 1; fi
    abs="$(cd "$(dirname "$f")" && pwd)/$(basename "$f")"
    name="$(basename "$f")"
    out="$OUT_DIR/${name}_hits.root"
    log="$WORK_DIR/${name}.log"
    if [ -s "$out" ]; then echo "already converted: $name"; return 0; fi
    # The converter always writes run = subrun = 0 for simulation, and PandoraInterface copies
    # those into its output. Use a private copy of the converter that writes the file number
    # (….<number>.FLOW…) instead, so events from different files can be told apart after merging.
    num="$(echo "$name" | sed -nE 's/.*\.([0-9]+)\.FLOW.*/\1/p')"
    num=$((10#${num:-0}))
    converter="$WORK_DIR/h5_to_root_ndlarflow_run${num}.py"
    sed -E "s/^            (run|subrun)ID = np.array\( \[0\], dtype='int32' \)$/            \1ID = np.array( [${num}], dtype='int32' )/" \
        "$LARRECOND/ndlarflow/h5_to_root_ndlarflow.py" > "$converter"
    if [ "$(grep -c "ID = np.array( \[${num}\], dtype='int32' )" "$converter")" -ne 2 ] && [ "$num" -ne 0 ]; then
        echo "  WARNING: couldn't set the run number in the converter (LArRecoND changed?); run will be 0"
    fi
    echo "Converting $name  (run number $num; log: $log)"
    (
        mkdir -p "$WORK_DIR/$name.tmp" && cd "$WORK_DIR/$name.tmp" || exit 1
        H5FLOW_NOMPI=1 python "$converter" "$abs" $IS_DATA $HIT_TYPE $LEGACY_MODE &&
        root -l -b -q "$LARRECOND/ndlarflow/rootToRootConversion.C+(true,\"${name}_hits_uproot.root\",\"$out.part\")"
    ) > "$log" 2>&1
    if [ $? -eq 0 ] && [ -s "$out.part" ] && grep -q "DONE!" "$log"; then
        mv "$out.part" "$out"
        echo "  done: $out ($(du -h "$out" | cut -f1))"
        rm -rf "$WORK_DIR/$name.tmp" "$converter"    # intermediate files, no longer needed
    else
        rm -f "$out.part"
        echo "  FAILED: see the end of $log"; return 1
    fi
}
export -f convert_one

# Compile ROOT's conversion macro once, before any parallel jobs use it
# (CompileMacro prints "(int) 1" on success; ROOT then also exits with 1, so check the printout)
root -l -b -q -e "gSystem->CompileMacro(\"$LARRECOND/ndlarflow/rootToRootConversion.C\", \"k\")" > "$WORK_DIR/compile_macro.log" 2>&1
grep -q "(int) 1" "$WORK_DIR/compile_macro.log" \
    || { echo "Couldn't compile rootToRootConversion.C: see $WORK_DIR/compile_macro.log"; exit 1; }

printf '%s\n' "$@" | xargs -P "$JOBS" -I{} bash -c 'convert_one "$1"' _ {}
