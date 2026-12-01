#!/bin/bash
# Run PandoraInterface + PandoraOuterface
# on converted input files (…FLOW.hdf5_hits.root from convert_flow.sh).
#
# Usage (in a Terminal set up with:  source ~/github/DUNE-local/pandora_env.sh):
#     ~/github/DUNE-local/run_pandora.sh MODE [-j N] FILE1_hits.root [FILE2_hits.root ...]
#   MODE = partial   PandoraSettings_LArRecoND_ThreeD_PartialCheated.xml
#          full      PandoraSettings_LArRecoND_ThreeD_Cheated.xml ("fully cheated")
#   -j N = run N files at the same time (each uses one CPU core; default 1)
#
# Output: ~/dune/data/output/<MODE>/<sample>_<number>/<sample>_<number>_outerface.root (+ logs)
# Files whose outerface output already exists are skipped, so you can simply run it again after an
# interruption. Geometry: set GEO=... and GEO_MANAGER=... before running to use a different one.
#
# Optional settings (set before the command, e.g.  TRACK_SCORE_CUT=-1 OUT_NAME=partial_cut-1 ...):
#   TRACK_SCORE_CUT  Outerface track-score cut (default 0.5 for partial, -1 for full; see below)
#   OUT_NAME         output folder name under ~/dune/data/output/ (default: MODE)
#   REUSE_INTERFACE  folder of an earlier run of the same MODE (e.g. ~/dune/data/output/partial):
#                    reuse its Interface output and run only the Outerface (minutes per file instead
#                    of up to hours). Use this to try a different TRACK_SCORE_CUT.
# Example: partially cheated files with both fits for every particle, from the existing Interface output:
#   TRACK_SCORE_CUT=-1 OUT_NAME=partial_cut-1 REUSE_INTERFACE=~/dune/data/output/partial \
#     ~/github/DUNE-local/run_pandora.sh partial -j 8 ~/dune/data/input/*_hits.root
set -u

MODE="${1:-}"; shift || true
# Track-score cut for the Outerface: particles scoring >= the cut get a track fit, the rest a shower
# fit; -1 = both fits for every particle. The fully cheated workflow doesn't calculate track scores
# (all are -1), so it needs -1 or no tracks are fitted at all. Override with TRACK_SCORE_CUT=...
case "$MODE" in
    partial) SETTINGS_FILE=PandoraSettings_LArRecoND_ThreeD_PartialCheated.xml; DEFAULT_CUT=0.5 ;;
    full)    SETTINGS_FILE=PandoraSettings_LArRecoND_ThreeD_Cheated.xml;        DEFAULT_CUT=-1 ;;
    *) echo "Usage: $0 partial|full [-j N] FILE1_hits.root [...]"; exit 1 ;;
esac
JOBS=1
if [ "${1:-}" = "-j" ]; then JOBS="$2"; shift 2; fi
[ $# -gt 0 ] || { echo "No input files given."; exit 1; }
command -v PandoraInterface > /dev/null || { echo "Pandora not set up: source ~/github/DUNE-local/pandora_env.sh"; exit 1; }

export MODE SETTINGS_FILE
export SETTINGS_DIR="${PANDORA_PROJECT_DIR:-$HOME/dune/pandora}/LArRecoND/settings"
export GEO="${GEO:-$HOME/dune/data/geometry/ND_GEO-v2026.03.06.root}"
export GEO_MANAGER="${GEO_MANAGER:-Default}"
export OUT="$HOME/dune/data/output/${OUT_NAME:-$MODE}"
export REUSE_INTERFACE="${REUSE_INTERFACE:-}"
if [ -n "$REUSE_INTERFACE" ] && [ ! -d "$REUSE_INTERFACE" ]; then echo "REUSE_INTERFACE folder not found: $REUSE_INTERFACE"; exit 1; fi
# Particle-ID templates: from CVMFS by default; if CVMFS isn't available (e.g. a university-managed
# Mac), a local copy in ~/dune/data/pid/ is used instead (guide 03, "Without CVMFS").
CVMFS_TEMPLATE=/cvmfs/larsoft.opensciencegrid.org/products/larsoft_data/v1_02_02/ParticleIdentification/dEdxrestemplates.root
DEDX_TEMPLATE="${DEDX_TEMPLATE:-}"
if [ -z "$DEDX_TEMPLATE" ] && [ ! -f "$CVMFS_TEMPLATE" ] && [ -f "$HOME/dune/data/pid/dEdxrestemplates.root" ]; then
    DEDX_TEMPLATE="$HOME/dune/data/pid/dEdxrestemplates.root"
fi
if [ -z "$DEDX_TEMPLATE" ] && [ ! -f "$CVMFS_TEMPLATE" ]; then
    echo "Particle-ID template not found: mount CVMFS (sudo ~/github/DUNE-local/mount_cvmfs.sh)"
    echo "or copy it to ~/dune/data/pid/ (guide 03, \"Without CVMFS\")."; exit 1
fi
mkdir -p "$OUT"
[ -f "$GEO" ] || { echo "Geometry not found: $GEO (guide 03, step 5)"; exit 1; }

TRACK_SCORE_CUT="${TRACK_SCORE_CUT:-$DEFAULT_CUT}"
# Outerface settings, once per mode: track-score cut (fix 3), calorimetry points (fix 6), geometry (fix 1)
sed -e "s|<TrackScoreCut>-1</TrackScoreCut>|<TrackScoreCut>${TRACK_SCORE_CUT}</TrackScoreCut>|" -e "/<\/pandora>/d" \
    "$SETTINGS_DIR/PandoraSettings_Outerface_Voxelize.xml" > "$OUT/outerface.xml"
cat >> "$OUT/outerface.xml" <<XML
    <ShouldSaveCaloPoints>true</ShouldSaveCaloPoints>
    <GeoFileName>${GEO}</GeoFileName>
    <GeoManagerName>${GEO_MANAGER}</GeoManagerName>
    <GeoVolumeName>volTPCActive</GeoVolumeName>
XML
[ -n "$DEDX_TEMPLATE" ] && echo "    <dEdxResTempFile>${DEDX_TEMPLATE}</dEdxResTempFile>" >> "$OUT/outerface.xml"
echo "</pandora>" >> "$OUT/outerface.xml"

run_one() {
    local in name num base dir iface
    in="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
    name="$(basename "$in")"
    num="$(echo "$name" | sed -nE 's/.*\.([0-9]+)\.FLOW.*/\1/p')"
    [ -n "$num" ] || { echo "SKIPPED (no .<number>.FLOW in name): $name"; return 1; }
    base="${name%%.flow*}_${num}"            # e.g. <sample>_0000000
    dir="$OUT/$base"
    if [ -s "$dir/${base}_outerface.root" ]; then echo "already done: $base"; return 0; fi
    mkdir -p "$dir" && cd "$dir" || return 1
    if [ -n "$REUSE_INTERFACE" ]; then
        # Outerface only, on the Interface output of an earlier run
        iface="$REUSE_INTERFACE/$base/${base}_interface.root"
        if [ ! -s "$iface" ]; then echo "  FAILED (no Interface output to reuse): $iface"; return 1; fi
        echo "running Outerface only: $base  ($(date +%H:%M))"
    else
        iface="${base}_interface.root"
        echo "running: $base  ($(date +%H:%M))"
        # Interface settings: real input name (fix 4), outputs named after the file (fix 7)
        sed -e "s|<EventFileName>LArRecoNDInput.root</EventFileName>|<EventFileName>${in}</EventFileName>|" \
            -e "s|<AnalysisFileName>LArRecoND.root</AnalysisFileName>|<AnalysisFileName>${base}_interface.root</AnalysisFileName>|" \
            -e "s|MCHierarchy.root|${base}_MCHierarchy.root|" \
            -e "s|EventHierarchy.root|${base}_EventHierarchy.root|" \
            "$SETTINGS_DIR/$SETTINGS_FILE" > "${base}_interface.xml"
        PandoraInterface -r AllHitsSliceNu -i "${base}_interface.xml" -e "$in" -g "$GEO" \
            -p -N -v volTPCActive -d volTPCActive -f SPMC -j Both > "${base}_interface.log" 2>&1
        if [ ! -s "${base}_interface.root" ]; then echo "  FAILED (Interface): see $dir/${base}_interface.log"; return 1; fi
    fi
    PandoraOuterface -f "$iface" -x "$OUT/outerface.xml" -o "${base}_outerface.root" \
        > "${base}_outerface.log" 2>&1
    if [ ! -s "${base}_outerface.root" ] || grep -q "WITHOUT ANY ANODE\|can't open file\|Could not find the geometry" "${base}_outerface.log"; then
        rm -f "${base}_outerface.root"
        echo "  FAILED (Outerface): see $dir/${base}_outerface.log"; return 1
    fi
    echo "  done: $base  ($(date +%H:%M))"
}
export -f run_one

echo "Mode: $MODE ($SETTINGS_FILE, track-score cut $TRACK_SCORE_CUT), $# file(s), $JOBS at a time; output in $OUT"
[ -n "$REUSE_INTERFACE" ] && echo "Outerface only, reusing the Interface output in $REUSE_INTERFACE"
printf '%s\n' "$@" | xargs -P "$JOBS" -I{} bash -c 'run_one "$1"' _ {}
echo "Finished. Outputs: ls $OUT/*/*_outerface.root"
