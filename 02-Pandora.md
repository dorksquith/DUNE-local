# 02 · Build Pandora on your Mac

:::{note} Before you start
This assumes you have done [01-CVMFS.md](01-CVMFS.md). If your Mac is managed by your university and you skipped CVMFS, do at least the [Check your laptop](01-CVMFS.md#check-your-laptop) section of guide 01 (it installs Apple's command-line tools, which this guide needs); in guide 03, follow [Without CVMFS](03-Data.md#without-cvmfs-laptop-only).
:::

This builds **Pandora** (the reconstruction) and **LArRecoND** (its DUNE Near Detector application, which provides `PandoraInterface` and `PandoraOuterface`) natively for macOS, in `~/dune/pandora`. It uses LArRecoND's own build script, which supports Apple Silicon and Intel Macs.

The build itself doesn't need CVMFS; running Pandora later does (the particle-ID templates come from it).

Same conventions as guide 01: one grey block at a time, and compare with **You should see**.

---

## Step 1 · Check git and conda

```bash
git --version
conda --version
```

**You should see** a git version (from Apple's command-line tools, installed in guide 01) and a conda version such as `conda 25.x.x`.

**If `conda: command not found`:**

- **If you already have Miniconda, Miniforge or Anaconda** (look for a folder like `~/miniconda3` or `~/miniforge3`), conda just isn't switched on in your Terminal. First check which shell your Terminal uses:
  ```bash
  echo $SHELL
  ```
  Then run the line for your shell (with your conda folder's name):
  ```bash
  ~/miniconda3/bin/conda init zsh      # if it printed /bin/zsh (the macOS default)
  ~/miniconda3/bin/conda init bash     # if it printed /bin/bash
  ```
  Close Terminal, open a new one, and try `conda --version` again.
- **If you have no conda at all**, install **Miniforge** (free, and uses the conda-forge channel by default): download the "arm64" installer for macOS from <https://github.com/conda-forge/miniforge>, run it with `bash ~/Downloads/Miniforge3-MacOSX-arm64.sh`, answer **yes** to the questions, then open a new Terminal.

---

**About `(base)` and `(dune)` at the start of your prompt:** once conda is switched on, your prompt starts with the name of the active conda **environment** (a self-contained set of software). `(base)` is conda's default; `(dune)` is the one you make in step 2. `conda activate dune` switches to it, `conda deactivate` switches back. If a command can't be found (e.g. `root-config`), check the prompt says `(dune)`.

---

## Step 2 · Make a conda environment with ROOT and CMake

**CMake** organises the compilation; **ROOT** is CERN's data-analysis framework, which Pandora reads and writes files with. Both go into a separate conda environment called `dune`, so they can't clash with anything else on your Mac:

```bash
conda create -n dune --override-channels -c conda-forge root cmake tbb-devel
```

**What this does:** makes a new environment `dune` and installs ROOT, CMake and `tbb-devel` (the CMake files for Intel's TBB threading library, which LArRecoND's build looks for) into it from **conda-forge**, a free community channel (`--override-channels` keeps conda from also using Anaconda's default channels, which can ask for a licence agreement). It first lists about 250 packages (ROOT, CMake, and everything they depend on, such as Python and Jupyter; about 0.5 GB to download), then asks `Proceed ([y]/n)?`: type `y` and press Return. The whole thing takes about 5–10 minutes; the last stage, `Executing transaction`, can sit for a few minutes with just a spinner.

**You should see** it finish with lines starting `# To activate this environment, use`.

Check it:

```bash
conda activate dune
cmake --version
root-config --version
echo $ROOTSYS
```

**You should see** your prompt start with `(dune)`, then a CMake version (e.g. `cmake version 4.5.1`), a ROOT version (e.g. `6.40.04`), and a path ending in `.../envs/dune`. If the last line is empty, run `source "$CONDA_PREFIX/bin/thisroot.sh"` and check again.

---

## Step 3 · Get LArRecoND

Make the folders for the build and for data, then download LArRecoND into the build folder:

```bash
mkdir -p ~/dune/pandora ~/dune/data
cd ~/dune/pandora
git clone https://github.com/PandoraPFA/LArRecoND.git
ls
```

**You should see** `LArRecoND` listed.

---

## Step 4 · Build

First switch on the `dune` environment in this Terminal window, then run the build script and save everything it prints to `build.log`:

```bash
conda activate dune
echo $ROOTSYS
export CMAKE_POLICY_VERSION_MINIMUM=3.5
export CC=/usr/bin/clang CXX=/usr/bin/clang++
cd ~/dune/pandora
./LArRecoND/scripts/build/build.sh 2>&1 | tee build.log
```

**Why the `export` line:** CMake 4 refuses to build projects that declare they need only a very old CMake. This tells it to treat them as CMake 3.5 projects instead, which works. It only lasts for this Terminal window.

**Why the `CC`/`CXX` line:** installing ROOT also brought conda's own compiler, and the `dune` environment sets `CC` to it but leaves `CXX` empty. CMake then mixes Apple's compiler with conda's, and the build stops (at Eigen) with `ld: -lto_library library filename must be 'libLTO.dylib'`. This line makes everything use Apple's compiler (from the command-line tools installed in guide 01), which works with conda's ROOT and with the ready-made LibTorch.

**What this does:** downloads and compiles, in order, PandoraPFA, PandoraSDK, PandoraMonitoring, Eigen, LibTorch (a ready-built machine-learning library for macOS), LArContent and LArRecoND, then downloads the machine-learning data files Pandora's algorithms need. The versions are fixed in `LArRecoND/scripts/tags.sh`.

**You should see:**
1. After `echo $ROOTSYS`: a path ending in `.../envs/dune`. If it prints an empty line, run `source "$CONDA_PREFIX/bin/thisroot.sh"` (step 2).
2. A long stream of download and compile messages. Expect about **15–30 minutes** (LArContent is the longest part; the machine-learning data at the end is about 260 MB). Leave the Mac plugged in and awake. Hundreds of `-- Installing:` lines scroll past after each package; that's normal.
3. At the very end: `Remember to source LArRecoND/scripts/tags.sh to setup your environment before running!`

If it stops early with an error, keep `~/dune/pandora/build.log` and see [If something goes wrong](#if-something-goes-wrong) below.

---

## Step 5 · Set up a Terminal for Pandora and test it

In **every new Terminal window** where you want to run Pandora:

```bash
source ~/github/DUNE-local/pandora_env.sh
```

**You should see** `Ready: conda env 'dune', ROOT 6.xx.xx, Pandora in /Users/yourname/dune/pandora`, and your prompt starting with `(dune)`. It also warns you if CVMFS isn't mounted.

Test the two programs (`-h` asks each for its list of options):

```bash
PandoraInterface -h | head -5
PandoraOuterface -h | head -12
```

(These are the copies in `~/dune/pandora/LArRecoND/build/`. The installed copies in `build/install/bin` don't work on macOS: a known LArRecoND issue.)

**You should see** the start of each program's help text: for the Interface, options `-r`, `-i`, `-e`; for the Outerface, a list of options including `-x`, `-f`, `-o`, `-g`, `-t` and `-v`. **If both print help, Pandora is built and ready.**

---

## If something goes wrong

| What you see | What to try |
|---|---|
| `ROOTSYS` empty, or CMake says it can't find ROOT | Run `conda activate dune` and `source "$CONDA_PREFIX/bin/thisroot.sh"` in the same window, then the build again. |
| `ld: -lto_library library filename must be 'libLTO.dylib'`, or `The C++ compiler … is not able to compile a simple test program` | You missed the `export CC=… CXX=…` line. Run it, then build again (see below). |
| `Compatibility with CMake < 3.5 has been removed from CMake` | You missed the `export CMAKE_POLICY_VERSION_MINIMUM=3.5` line. Run it, then build again (see the next row). |
| The build stops partway (e.g. at a download) | Fix the cause, then run the same commands again. Finished packages (PandoraPFA, PandoraSDK, PandoraMonitoring, LArContent, LibTorch) are skipped. Two steps don't skip: first run `cd ~/dune/pandora` and then `rm -rf eigen/build LArRecoND/build`, or the build stops with `mkdir: build: File exists`. (`rm -rf` deletes without asking and can't be undone: check the line before pressing Return.) |
| A package's clone exists but it failed to compile | The build will skip it next time. Delete that package's folder before building again, e.g. `cd ~/dune/pandora` then `rm -rf PandoraSDK`. |
| Compiler errors | Keep `build.log`. Search it for the first `error:` line (`grep -n "error:" build.log \| head`) and send that line to your supervisor, or report it to the LArRecoND developers. |
| `PandoraInterface: command not found` | Run `source ~/github/DUNE-local/pandora_env.sh` in this window first. |
| `Could not find a package configuration file provided by "TBB"` (while configuring LArRecoND, near the end) | Your `dune` environment lacks `tbb-devel`. Run `conda install -n dune --override-channels -c conda-forge tbb-devel`, then build again (see below). |
| You want to start again cleanly | `cd ~/dune` then `rm -rf pandora` (this deletes the whole build, without asking), and go back to step 3. |

## Updating later

To pick up a newer LArRecoND:

```bash
cd ~/dune/pandora/LArRecoND && git pull
cd ~/dune/pandora && ./LArRecoND/scripts/build/build.sh 2>&1 | tee build.log
```

## Sources

- LArRecoND README, "Personal Machine (Linux or MacOS)": in `LArRecoND/README.md` after step 3.
- Build script: `LArRecoND/scripts/build/build.sh` and `build_functions.sh`.
