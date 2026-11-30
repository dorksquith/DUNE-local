#!/bin/bash
# Copy FLOW files (or converted _hits.root files, see SUFFIX) from Fermilab to the laptop, one file at a time, with a timestamped line per file
# (so a log can be followed with tail -f). Files you already have are skipped, so it can simply be
# run again after an interruption.
#
# Usage:   copy_flow.sh [-j N] PATTERN
#   PATTERN = file numbers to copy, as a shell pattern: '00001??' = 0000100-0000199,
#             '0000[1-2]??' = 0000100-0000299, '*' = all
#   -j N    = copy N files at once (default 2)
# Which sample: set REMOTE_DIR (the FLOW folder at Fermilab) and SAMPLE (the file-name part before
# .0000000.FLOW.hdf5) before running; your supervisor will tell you these.
# Example (background, with a log; keep the lid open):
#   export REMOTE_DIR=<FLOW folder> SAMPLE=<sample>
#   nohup caffeinate -is ~/github/DUNE-local/copy_flow.sh -j 2 '0000[1-2]??' > ~/dune/data/copy.log 2>&1 &
#   tail -f ~/dune/data/copy.log
# Converted files from a gpvm conversion (guide 03, "On a gpvm instead"): also set
#   SUFFIX=.FLOW.hdf5_hits.root DEST=~/dune/data/input REMOTE_DIR=<folder with the converted files>
#
# Where from / to (change by setting these before running):
REMOTE_HOST="${REMOTE_HOST:-dunegpvm06.fnal.gov}"
REMOTE_DIR="${REMOTE_DIR:-}"
SAMPLE="${SAMPLE:-}"
DEST="${DEST:-$HOME/dune/data/flow}"
SUFFIX="${SUFFIX:-.FLOW.hdf5}"
set -u

JOBS=2
if [ "${1:-}" = "-j" ]; then JOBS="$2"; shift 2; fi
PATTERN="${1:-}"
[ -n "$PATTERN" ] || { echo "Usage: $0 [-j N] PATTERN   (e.g. '00001??')"; exit 1; }
[ -n "$REMOTE_DIR" ] && [ -n "$SAMPLE" ] || { echo "Set REMOTE_DIR=<FLOW folder> and SAMPLE=<sample> first (see the top of this script)"; exit 1; }
mkdir -p "$DEST"

echo "$(date +%H:%M:%S) listing $REMOTE_HOST:$REMOTE_DIR/$SAMPLE.$PATTERN$SUFFIX"
names="$(ssh "$REMOTE_HOST" "cd '$REMOTE_DIR' && ls $SAMPLE.$PATTERN$SUFFIX" 2>/dev/null)"
[ -n "$names" ] || { echo "No files found (Kerberos ticket expired? try: /usr/bin/kinit yourname@FNAL.GOV)"; exit 1; }
total=$(echo "$names" | wc -l | tr -d ' ')
todo="$(echo "$names" | while read -r n; do [ -s "$DEST/$n" ] || echo "$n"; done)"
ntodo=$( [ -n "$todo" ] && echo "$todo" | wc -l | tr -d ' ' || echo 0)
echo "$(date +%H:%M:%S) $total file(s) match, $((total - ntodo)) already here, $ntodo to copy, $JOBS at a time"
[ "$ntodo" -gt 0 ] || exit 0

copy_one() {
    local n="$1" t0=$SECONDS
    if rsync -a --timeout=300 "$REMOTE_HOST:$REMOTE_DIR/$n" "$DEST/" 2>/dev/null; then
        echo "$(date +%H:%M:%S) done   $n  ($(du -h "$DEST/$n" | cut -f1), $((SECONDS - t0)) s)"
    else
        echo "$(date +%H:%M:%S) FAILED $n  (run again later; it will be retried)"
        return 1
    fi
}
export -f copy_one
export REMOTE_HOST REMOTE_DIR DEST

echo "$todo" | xargs -P "$JOBS" -I{} bash -c 'copy_one "$1"' _ {}
echo "$(date +%H:%M:%S) finished: $(ls "$DEST"/$SAMPLE.*$SUFFIX 2>/dev/null | wc -l | tr -d ' ') $SUFFIX files in $DEST"
