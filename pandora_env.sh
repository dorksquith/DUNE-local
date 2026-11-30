# Set up this Terminal window for running Pandora.
# Usage:   source ~/github/DUNE-local/pandora_env.sh
# (use "source", not "./": it has to change the current window's settings)

export PANDORA_PROJECT_DIR="${PANDORA_PROJECT_DIR:-$HOME/dune/pandora}"
CONDA_ENV_NAME="${CONDA_ENV_NAME:-dune}"

# 1. The conda environment with ROOT and CMake (guide 02, step 2)
if [ -z "${CONDA_EXE:-}" ]; then
    for base in "$HOME/miniconda3" "$HOME/miniforge3" "$HOME/anaconda3"; do
        [ -f "$base/etc/profile.d/conda.sh" ] && CONDA_EXE="$base/bin/conda" && break
    done
fi
if [ -z "${CONDA_EXE:-}" ]; then
    echo "pandora_env.sh: conda not found (guide 02, step 1)."
    return 1 2>/dev/null || exit 1
fi
source "$(dirname "$CONDA_EXE")/../etc/profile.d/conda.sh"
if ! conda activate "$CONDA_ENV_NAME" 2>/dev/null; then
    echo "pandora_env.sh: no conda environment called '$CONDA_ENV_NAME' (guide 02, step 2)."
    return 1 2>/dev/null || exit 1
fi
# ROOT's own setup, in case the environment didn't set ROOTSYS
if [ -z "${ROOTSYS:-}" ] && [ -f "$CONDA_PREFIX/bin/thisroot.sh" ]; then
    source "$CONDA_PREFIX/bin/thisroot.sh"
fi

# 2. Pandora (sets MY_TEST_AREA and where Pandora looks for settings and ML data)
if [ -f "$PANDORA_PROJECT_DIR/LArRecoND/scripts/tags.sh" ]; then
    source "$PANDORA_PROJECT_DIR/LArRecoND/scripts/tags.sh" "$PANDORA_PROJECT_DIR" > /dev/null
    # Use the programs in LArRecoND/build: on macOS the installed copies in build/install/bin
    # can't find their own library (libLArRecoND), while these can.
    export PATH="$PANDORA_PROJECT_DIR/LArRecoND/build:$PATH"
else
    echo "pandora_env.sh: no Pandora build in $PANDORA_PROJECT_DIR yet (guide 02, steps 3-4)."
fi

# 3. Is CVMFS mounted? (needed at run time for the particle-ID templates)
if [ ! -d /cvmfs/larsoft.opensciencegrid.org/products ] && [ ! -f "$HOME/dune/data/pid/dEdxrestemplates.root" ]; then
    echo "pandora_env.sh: CVMFS not mounted. Run: sudo ~/github/DUNE-local/mount_cvmfs.sh"
    echo "                (or, without CVMFS, copy the particle-ID template: guide 03, \"Without CVMFS\")"
fi

echo "Ready: conda env '$CONDA_ENV_NAME', ROOT $(root-config --version 2>/dev/null || echo 'not found'), Pandora in $PANDORA_PROJECT_DIR"
