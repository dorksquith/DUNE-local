# 03 · Get data onto your laptop

:::{note} Before you start
This assumes you have done [01-CVMFS.md](01-CVMFS.md) and [02-Pandora.md](02-Pandora.md): the converter uses the `dune` conda environment and the Pandora build from guide 02. If you skipped CVMFS, follow [Without CVMFS](#without-cvmfs-laptop-only) in step 4. You also need a **Fermilab computing account**.
:::

:::{tip} Big samples belong on the grid
Copying large amounts of data to a laptop and processing it there is slow and not advised. A laptop is for **developing and testing**: a few to a few tens of FLOW files. For whole samples (hundreds of files or more), run the processing on the Fermilab grid, submitting jobs from a gpvm, and copy only the small output files you analyse.
:::

**Where each step runs**

| Step | Laptop | gpvm |
|---|---|---|
| 1 · Make the data folders | Yes | Not needed: use your folder under `/exp/dune/data/users/` |
| 2 · Copy files from Fermilab | Yes (2.3 is a look-around on the gpvm) | Not needed: the files are already there |
| 3 · Set up the converter | Yes | Different set-up: see [On a gpvm instead](#on-a-gpvm-instead) in step 4 |
| 4 · Convert the FLOW files | Yes | Yes: see [On a gpvm instead](#on-a-gpvm-instead) |
| Without CVMFS | Only on a laptop without CVMFS | Not needed: gpvms have CVMFS |
| 5 · Convert the geometry | Yes | Yes, with ROOT from LArRecoND's `Alma9_FNAL.sh` set-up instead of `pandora_env.sh` |

Pandora needs two kinds of file that live at Fermilab, not on CVMFS:

| File | What it is | Example name |
|---|---|---|
| **FLOW file** | ND-LAr simulation (or data) after the ndlar-flow processing, in HDF5 format. About 100 MB each | `<sample>.0000000.FLOW.hdf5` |
| **Geometry** | The detector description | `nd_hall_with_lar_tms_sand_drift1_v2026.03.06.gdml` |

Pandora can't read the FLOW files directly: you convert each one on the laptop to a ROOT file (`…FLOW.hdf5_hits.root`) with LArRecoND's converter (steps 3–4). This replaces the grid conversion jobs at Fermilab, and uses the same settings.

The settings files come with LArRecoND (`~/dune/pandora/LArRecoND/settings/`), and the particle-ID templates come from CVMFS (guide 01).

**Copy the files yourself** from your own Fermilab account. We've been advised not to run AI assistants (such as Claude) on the gpvms.

---

## Step 1 · Make the data folders (on the laptop)

```bash
mkdir -p ~/dune/data/flow ~/dune/data/input ~/dune/data/geometry ~/dune/data/output
ls ~/dune/data
```

**You should see** `flow  geometry  input  output`: FLOW files go in `flow`, converted files in `input`, Pandora's results in `output`.

---

## Step 2 · Copy files from Fermilab

You find the files by logging in to a gpvm and looking, then copy them **from your laptop** with `scp`.

**Which computer am I on?** Look at the prompt. On the laptop it's your usual prompt (e.g. `(base) …` or `(dune) …`, ending in `$` or `->`); on a gpvm it looks like `[yourname@dunegpvm06 ~]$`. Commands marked **on the laptop** must be typed at a laptop prompt: if a window is logged in to a gpvm, type `exit` to come back (or open a new window). Where a path contains `yourname`, use your Fermilab username.

### 2.1 Get a Kerberos ticket (on the laptop)

Fermilab logins use Kerberos tickets instead of passwords. In a laptop Terminal:

```bash
kinit yourname@FNAL.GOV
```

It asks for your Fermilab (Kerberos) password. **You should see** `Placing tickets for 'yourname@FNAL.GOV' in cache …`. A line `kinit: The KCM cache type has been deprecated` is harmless. The ticket lasts about a day; run `kinit` again when logins start failing. To see when it expires: `klist` (look at the `krbtgt/FNAL.GOV@FNAL.GOV` line). If `klist` says `Credentials cache … not found` although logins work, another Kerberos installation (e.g. from MacPorts or conda) is first on your PATH (`which -a klist` shows them): use the Mac's own `/usr/bin/klist` and `/usr/bin/kinit` instead. If `kinit` fails, your Mac isn't set up for Fermilab's Kerberos yet: follow Fermilab's computing documentation for Kerberos on a Mac, or ask your supervisor.

### 2.2 Tell SSH your Fermilab username (on the laptop, once)

Your Fermilab username may differ from your Mac's (which is what `$USER` gives on the laptop). Tell SSH it once, so the commands below work exactly as written. Open (or create) the SSH settings file:

```bash
mkdir -p ~/.ssh
touch ~/.ssh/config
open -e ~/.ssh/config
```

Add these lines at the end, with **your** Fermilab username instead of `yourname`, then save and close:

```text
Host *.fnal.gov
    User yourname
    GSSAPIAuthentication yes
```

(`GSSAPIAuthentication yes` makes SSH log you in with your Kerberos ticket from 2.1.)

### 2.3 Log in and find the files (on the gpvm)

```bash
ssh dunegpvm06.fnal.gov
```

(Any of `dunegpvm01` … `dunegpvm15` works.) **You should see** a long Fermilab notice, then a prompt like `[yourname@dunegpvm06 ~]$` (with your Fermilab username).

- **If you see `WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!`**: the gpvm's identity is different from the one your laptop remembers. Usually the machine was rebuilt, but this is also what an attack looks like. To check it yourself: the login usually still succeeds (Kerberos makes the gpvm prove its identity, which an impostor can't easily do), so once logged in run `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` and compare the `SHA256:…` fingerprint with the one in the warning. (For a second opinion, from another gpvm run `ssh-keyscan -t ed25519 dunegpvm06.fnal.gov 2>/dev/null | ssh-keygen -lf -`.) If they match, on the **laptop** run `ssh-keygen -R dunegpvm06.fnal.gov` (with the machine's name) and log in again; it asks you to accept the new key: type `yes`.

**Don't source any setup scripts** (such as `setup_dune.sh` or an `SL7_FNAL.sh`) just to look at files. Plain `ls` needs no setup, and SL7 scripts break ordinary commands on the Alma 9 gpvms (`ls` then complains about `libselinux.so.1`). If you've already sourced one, `exit` and log in again.

Find the FLOW files of your sample. Your supervisor will tell you its **FLOW folder** (a path under `/pnfs/dune/persistent/…`) and its **sample name** (the part of each file name before `.0000000.FLOW.hdf5`). In the commands below, replace `<FLOW folder>` and `<sample>` with these:

```bash
ls -lh <FLOW folder>/ | head
ls /pnfs/dune/persistent/physicsgroups/dunendsim/geometries/
```

The second line lists the geometry versions; pick the one your sample was made with (e.g. `v2026.03.06/nd_hall_with_lar_tms_sand_drift1_v2026.03.06.gdml`). Note the full paths, then leave the gpvm:

```bash
exit
```

### 2.4 Copy (on the laptop)

:::{warning} Fermilab's scratch space is cleaned automatically
Files in `/pnfs/dune/scratch` are deleted after a while to make room. Keep anything you need in `/exp/dune/data/users/yourname/`, a `persistent` area, or on your laptop.
:::

Back in a laptop Terminal, copy files with `scp` (secure copy: `scp` **where it is** **where it goes**). This copies the first two FLOW files of your sample (`000000[01]` means "ending in 0 or 1"; the quotes are needed for that) and the geometry:

```bash
cd ~/dune/data/flow
scp "dunegpvm06.fnal.gov:<FLOW folder>/<sample>.000000[01].FLOW.hdf5" .
scp dunegpvm06.fnal.gov:/pnfs/dune/persistent/physicsgroups/dunendsim/geometries/v2026.03.06/nd_hall_with_lar_tms_sand_drift1_v2026.03.06.gdml ~/dune/data/geometry/
ls -lh ~/dune/data/flow ~/dune/data/geometry
```

(The ` .` at the end of the first `scp` means "into the current folder".) **You should see** a progress line for each file reaching 100%, then the files listed. From home, expect about 0.5 MB/s: 3–4 minutes per FLOW file. Start with **two or three** FLOW files; a whole sample can be tens of GB. For more files, use `copy_flow.sh` instead (see below): it copies in the background with a log, and skips files you already have, so it can simply be re-run after an interruption (files first copied with `scp` are sent once more, because `scp` doesn't keep their timestamps). A warning that the connection `is not using a post-quantum key exchange algorithm` is about Fermilab's older SSH software and can be ignored.

**More files, in the background** (e.g. files 0–99). `nohup … &` keeps it running if you close the window, `caffeinate -is` stops the Mac sleeping (keep the lid open), and the log gets one line per file:

```bash
export REMOTE_DIR=<FLOW folder> SAMPLE=<sample>
nohup caffeinate -is ~/github/DUNE-local/copy_flow.sh -j 2 '00000??' > ~/dune/data/copy.log 2>&1 &
tail -f ~/dune/data/copy.log
```

(`'00000??'` means files 0000000–0000099; `'*'` means all. Ctrl-C stops watching, not the copy. If it stops early because the Kerberos ticket expired, run `/usr/bin/kinit yourname@FNAL.GOV` and the `nohup` line again.)

---

## Step 3 · Set up the converter (on the laptop, once)

LArRecoND's converter (`~/dune/pandora/LArRecoND/ndlarflow/`) needs a few Python packages, including **h5flow** from the ND-LAr software. Add them to the `dune` environment. Run the `conda install` line **on its own** (it asks a question):

```bash
conda activate dune
conda install -n dune --override-channels -c conda-forge h5py awkward uproot pyyaml tqdm
```

Type `y` at `Proceed ([y]/n)?`. When it has finished, `Executing transaction: done`, run:

```bash
cd ~/dune
git clone https://github.com/lbl-neutrino/h5flow.git
pip install ./h5flow
python -c "import h5flow, uproot, awkward, h5py; print('converter packages OK')"
```

**You should see** `Successfully installed h5flow-…`, then `WARNING:root:Running without mpi4py …` (harmless: h5flow's parallel mode isn't needed) and `converter packages OK`.

---

## Step 4 · Convert the FLOW files (laptop or gpvm)

`convert_flow.sh` runs LArRecoND's two conversion stages (HDF5 → ROOT with `h5_to_root_ndlarflow.py`, then one entry per event with the ROOT macro `rootToRootConversion.C`) for each file you give it, with the settings of the Fermilab grid scripts (simulation, "prompt" hits), except legacy mode 0 instead of 2, which keeps the microsecond time stamps (`unix_ts_usec`).

```bash
source ~/github/DUNE-local/pandora_env.sh
~/github/DUNE-local/convert_flow.sh -j 4 ~/dune/data/flow/*.FLOW.hdf5
ls -lh ~/dune/data/input
```

For more than a handful of files (each takes a minute or two per core), run it in the background with a log instead of the middle line:

```bash
nohup caffeinate -is ~/github/DUNE-local/convert_flow.sh -j 4 ~/dune/data/flow/*.FLOW.hdf5 > ~/dune/data/convert.log 2>&1 &
tail -f ~/dune/data/convert.log
```

**You should see**, for each file, `Converting …` and, a minute or two later, `done: ~/dune/data/input/….FLOW.hdf5_hits.root (about 20M)`. The ROOT stage prints about a hundred compiler warnings (`variable length arrays …`, `may be uninitialized`, `duplicate -rpath`); they go into the log in `~/dune/data/convert_work/` and are harmless.

If a file says `FAILED`, look at the end of its log: `tail -30 ~/dune/data/convert_work/<file name>.log`.

---

### On a gpvm instead

Converting at Fermilab means copying about 5 times less (the converted files are ~20 MB each, the FLOW files ~110 MB). Measured from home in the UK: about 0.55 MB/s for one copy and only about 0.7 MB/s for two at once, so for a 999-file sample that's ~8 hours of copying instead of ~40. For tens of files, copying the FLOW files to the laptop is fine. **This route hasn't been tested yet.** You type these commands yourself on the gpvm.

Once, on the gpvm (set up a working folder, the converter and its Python packages):

```bash
mkdir -p /exp/dune/data/users/$USER/dune-local && cd /exp/dune/data/users/$USER/dune-local
git clone https://github.com/PandoraPFA/LArRecoND.git
source LArRecoND/scripts/setup/Alma9_FNAL.sh
python3 -m venv flow.venv && source flow.venv/bin/activate
git clone https://github.com/lbl-neutrino/h5flow.git && pip install ./h5flow uproot awkward
```

Once, on the laptop (copy the script there):

```bash
scp ~/github/DUNE-local/convert_flow.sh dunegpvm06.fnal.gov:/exp/dune/data/users/yourname/dune-local/
```

Each time, on the gpvm (`nohup … &` keeps it running after you log out; output goes to `/exp/dune/data`, not scratch):

```bash
cd /exp/dune/data/users/$USER/dune-local
source LArRecoND/scripts/setup/Alma9_FNAL.sh && source flow.venv/bin/activate
export LARRECOND=$PWD/LArRecoND OUT_DIR=/exp/dune/data/users/$USER/converted WORK_DIR=/exp/dune/data/users/$USER/convert_work
nohup ./convert_flow.sh -j 4 <FLOW folder>/*.FLOW.hdf5 > convert.log 2>&1 &
tail -f convert.log
```

(`tail -f` shows progress as it happens; Ctrl-C stops watching, not the conversion.) Then, on the laptop, copy the converted files straight into `input/` and skip the laptop conversion. `copy_flow.sh` does this too: the extra settings tell it to fetch the converted files into `input/` instead of FLOW files into `flow/`. It runs in the background with a log, and `caffeinate -is` stops the Mac sleeping (keep the lid open):

```bash
export REMOTE_DIR=/exp/dune/data/users/yourname/converted SAMPLE=<sample>
export SUFFIX=.FLOW.hdf5_hits.root DEST=~/dune/data/input
nohup caffeinate -is ~/github/DUNE-local/copy_flow.sh -j 2 '*' > ~/dune/data/copy_converted.log 2>&1 &
tail -f ~/dune/data/copy_converted.log
```

**You should see** a line saying how many files match and how many are to copy, then one `done` line per file. Ctrl-C stops watching, not the copy. If it stops early (e.g. the Kerberos ticket expired), run `/usr/bin/kinit yourname@FNAL.GOV` and the `nohup` line again: files already copied are skipped. The `export` lines only last for that Terminal window, so open a new window before copying FLOW files again.

---

### Without CVMFS (laptop only)

For a laptop without CVMFS, e.g. a university-managed Mac.

The only thing Pandora runs take from CVMFS is the Outerface's particle-ID template (25 kB). Copy it once from a gpvm, which has CVMFS (on the laptop):

```bash
mkdir -p ~/dune/data/pid
scp dunegpvm06.fnal.gov:/cvmfs/larsoft.opensciencegrid.org/products/larsoft_data/v1_02_02/ParticleIdentification/dEdxrestemplates.root ~/dune/data/pid/
ls -lh ~/dune/data/pid
```

**You should see** `dEdxrestemplates.root`, about 25K. `run_pandora.sh` uses it automatically when CVMFS isn't mounted.

---

## Step 5 · Convert the geometry to ROOT format (laptop or gpvm, once)

Pandora reads the geometry as a ROOT file. Convert it with ROOT from guide 02:

```bash
source ~/github/DUNE-local/pandora_env.sh
cd ~/dune/data/geometry
root -l -b -q -e 'TGeoManager::LockDefaultUnits(kFALSE); TGeoManager::SetDefaultUnits(TGeoManager::kRootUnits); TGeoManager::Import("nd_hall_with_lar_tms_sand_drift1_v2026.03.06.gdml"); gGeoManager->Export("ND_GEO-v2026.03.06.root");'
ls -lh
```

**You should see** about a dozen `Info in <TGeoManager…>` lines, ending `modeler ready` and `Exporting Default …`, then a new file `ND_GEO-v2026.03.06.root` (about 2 MB) next to the `.gdml` one. A warning `Found 2 GDML entities missing explicit units` is expected and harmless: the two are `<position name="center"/>` and `<rotation name="identity"/>`, which have no values at all (all zero), and zero is the same in any units.

Then find the name of the **geometry manager** inside it, which PandoraOuterface needs:

```bash
root -l -b -q -e 'TFile f("ND_GEO-v2026.03.06.root"); f.ls();'
```

**You should see** a line containing `TGeoManager`. The name right after it is the geometry manager name: for this geometry `KEY: TGeoManager  Default;1`, so `Default` (also the Outerface's default).

---

## Next

Your laptop now has everything needed to run Pandora. How to run it for a particular analysis (which settings, which samples) belongs to that analysis's own project, not to these guides. `run_pandora.sh` in this folder is a starting point: the comments at its top explain how to use it.
