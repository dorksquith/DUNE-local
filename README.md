# DUNE-local

## About

How to run DUNE Near Detector software (Pandora) on your own Mac, using a local **CernVM-FS (CVMFS)** client instead of the Fermilab gpvms.

These guides assume **no prior experience** with CVMFS, building physics software, or the Mac Terminal beyond typing commands. Follow them in order. Each step says what to type, what it does, and what you should see.

**Read them online:** <https://dorksquith.github.io/DUNE-local/> (updated automatically whenever the guides change).

## Getting this folder

You need your own copy of this folder for its scripts (the guides use them). In Terminal:

```bash
mkdir -p ~/github
cd ~/github
git clone https://github.com/dorksquith/DUNE-local.git
cd DUNE-local
```

No GitHub account is needed. **You should see** `Cloning into 'DUNE-local'...` and a few lines ending in `done.`

Later, to get the newest version of the guides: `cd ~/github/DUNE-local` then `git pull`.

(No `git` yet? It comes with Apple's command-line tools: run `xcode-select --install` first, see [Apple's command-line tools](01-CVMFS.md#apples-command-line-tools) in guide 01.)

## Reading the guides in your browser

The easiest way to read the guides is the website above. To preview them from your own copy instead (for example after editing a guide), use **Jupyter Book**. Set up three short commands (aliases) once, for your shell. Not sure which shell you have? Run `echo $SHELL`: it ends in `zsh` (the Mac default) or `bash`.

::::{tab-set}
:::{tab-item} zsh (Mac default)
```bash
grep -q "alias jupex=" ~/.zshrc 2>/dev/null || cat >> ~/.zshrc <<'ALIASES'

# Jupyter Book helpers: vpy = make/activate a Python environment in .venv,
# pir = install the folder's requirements, jupex = preview the book in a browser
alias vpy='[ -d .venv ] || python3 -m venv .venv; source .venv/bin/activate'
alias pir='pip install -r requirements.txt'
alias jupex='jupyter book start --execute'
ALIASES
source ~/.zshrc
```
:::
:::{tab-item} bash
```bash
grep -q "alias jupex=" ~/.bash_profile 2>/dev/null || cat >> ~/.bash_profile <<'ALIASES'

# Jupyter Book helpers: vpy = make/activate a Python environment in .venv,
# pir = install the folder's requirements, jupex = preview the book in a browser
alias vpy='[ -d .venv ] || python3 -m venv .venv; source .venv/bin/activate'
alias pir='pip install -r requirements.txt'
alias jupex='jupyter book start --execute'
ALIASES
source ~/.bash_profile
```
:::
::::

(The `grep -q … ||` part means the aliases are only added once, even if you paste the block again.) Then, to view the guides:

```bash
cd ~/github/DUNE-local
vpy; pir; jupex
```

**You should see** pip installing Jupyter Book (the first time only; it may also offer to install **Node.js**, which it needs: answer `y`), then a line with an address like `http://localhost:3000`. Open that address in your browser (⌘-click it in Terminal). Leave the Terminal window open while you read; Ctrl-C stops the preview. Your prompt now starts with `(.venv)`: that's the book's Python environment, separate from the `dune` one in guide 02. Type `deactivate` to leave it, or just open a new window.

The same three commands work in any folder with a `myst.yml` and a `requirements.txt`, such as your analysis project's book.

## Who this is for

- Written and tested for an **Apple Silicon Mac** (M1, M2, M3, … chips). Notes in each guide say what to change on an **Intel Mac** or on **Linux**.
- You need: an admin (password) account on the laptop (only for CVMFS, guide 01; on a university-managed Mac, skip guide 01 and see [Without CVMFS](03-Data.md#without-cvmfs-laptop-only) in guide 03), about **30 GB** of free disk, a network connection, and **conda** (Miniconda, Miniforge or Anaconda; guide 02 says how to get it). For guide 03 you also need a **Fermilab computing account**.
- No Homebrew needed.

## Tips for typing commands

- Copy a whole grey block and press Return, unless it contains a command that **asks a question** (e.g. conda's `Proceed ([y]/n)?`). Run that command on its own, answer it, and paste the rest only after it finishes; otherwise the following lines are taken as answers to the question and don't run.
- If a block's last line doesn't seem to have run, press Return once more.
- Your prompt starts with `(base)` or `(dune)`: the active conda environment (guide 02 explains).

## How things are laid out

This folder holds only instructions and small scripts. Anything large goes in `~/dune` (in your home folder), which should **not** be in git:

```text
~/github/DUNE-local/      ← this folder: guides and scripts (fine to keep in git)
~/dune/
├── pandora/              ← the Pandora build (several GB)
└── data/                 ← input files, geometry, outputs
/cvmfs/...                ← DUNE and LArSoft repositories, mounted by CVMFS (read-only)
```

`~` means your home folder (e.g. `/Users/yourname`). Your own analysis projects then point at files in `~/dune`.

**Put this folder at `~/github/DUNE-local`.** Every command in these guides assumes that location, so you can paste them unchanged. If you received the folder as a download, move it there:

```bash
mkdir -p ~/github
mv ~/Downloads/DUNE-local ~/github/
```

(Change `~/Downloads/DUNE-local` to wherever the folder is now.) If you'd rather keep it somewhere else, replace `~/github/DUNE-local` with your location in every command you copy.

## Steps, in order

| Guide | What it does | Time |
|---|---|---|
| [01-CVMFS.md](01-CVMFS.md) | Check the laptop, install macFUSE and the CVMFS client, configure it for DUNE, mount it | 30–60 min, including three restarts |
| [02-Pandora.md](02-Pandora.md) | Make a conda environment with ROOT and CMake, build Pandora in `~/dune/pandora` | 10 min of typing, then 20–40 min of downloading and building |
| [03-Data.md](03-Data.md) | Copy FLOW files and the geometry from Fermilab into `~/dune/data`, convert them for Pandora | 30 min for two files (mostly copying) |

**After every restart** of the Mac, re-mount CVMFS: `sudo ~/github/DUNE-local/mount_cvmfs.sh`.

**In every new Terminal window** where you want to run Pandora: `source ~/github/DUNE-local/pandora_env.sh`.

## Why not use the software on CVMFS directly?

The DUNE software on CVMFS (what `setup_dune.sh` loads on the gpvms) is built for **Intel Linux**, so a Mac can't run it. CVMFS is still useful on a Mac for the **data files** it carries, such as the particle-ID templates in the LArSoft repository. Pandora itself is built natively for macOS (guide 02), with LArRecoND's own build script.

## Files

| File | What it is |
|---|---|
| `01-CVMFS.md`, `02-Pandora.md`, `03-Data.md` | The guides |
| `mount_cvmfs.sh` | Mounts the CVMFS repositories. Run with `sudo` after each restart |
| `pandora_env.sh` | Sets up a Terminal for running Pandora. `source` it in each new window |
| `copy_flow.sh` | Copies FLOW files (or files converted on a gpvm) from Fermilab one at a time, with a timestamped log line each; skips files already copied |
| `convert_flow.sh` | Converts FLOW `.hdf5` files to Pandora's ROOT input (guide 03, step 4) |
| `run_pandora.sh` | Runs PandoraInterface + PandoraOuterface (partially or fully cheated) on converted files, several at once, skipping finished ones |

## Status

These guides were written from the CVMFS and LArRecoND documentation and code. If a step doesn't behave as described, note what you saw and fix the guide, so the next person doesn't hit it.
