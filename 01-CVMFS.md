# 01 · Install and mount CVMFS

## What is CVMFS and why do I want it?

**CVMFS** (CernVM-FS) is a read-only file system. It fetches software and data from CERN and Fermilab servers when you first open a file, and keeps a local copy (a cache) for next time. Once it's set up, the DUNE repositories appear under `/cvmfs/` like ordinary folders.

Why that helps on a laptop:
- **The same files as on the gpvms, at the same paths.** Data files that DUNE software and scripts expect (for example the particle-ID templates in the LArSoft repository) are at exactly the same `/cvmfs/...` paths as at Fermilab or CERN, so settings files and scripts work unchanged.
- **Nothing to copy or keep up to date.** You don't hunt for files on a gpvm and copy them across; CVMFS fetches only the files you actually open, and always the current version.
- **Quick after first use.** Files you've opened stay in a local cache (up to 10 GB with these settings), so they open quickly next time, usually even offline.

What it **can't** do: run DUNE's ready-made programs. Those are built for Intel Linux, so a Mac can't run them. Programs you need are built for the Mac instead (for Pandora, see guide 02).

**How to use this guide**
- Open **Terminal** (Applications → Utilities → Terminal, or press ⌘-Space and type "Terminal").
- Copy each grey block into Terminal and press Return. Do one block at a time and compare with **You should see** before moving on.
- Commands starting with `sudo` ask for **your Mac login password**. Nothing appears on screen while you type it; that's normal.
- Text after `#` on a line is a comment. Terminal ignores it.

---

## Check your laptop

### macOS version and chip

```bash
sw_vers -productVersion
uname -m
```

**You should see** a version number (e.g. `26.1`) and then `arm64`.
- If the second line says `x86_64`, you have an **Intel Mac**: in [Allow kernel extensions](#allow-kernel-extensions-once) and [Install CVMFS](#install-cvmfs) below, choose the **Intel** tab.

### Is your laptop managed by your university or employer?

Device-management software can block the system extensions CVMFS needs, or remove software without asking.

```bash
profiles status -type enrollment
```

**You should see** both lines ending in `No`:
```text
Enrolled via DEP: No
MDM enrollment: No
```

- If either says **Yes**, your laptop is **managed** (owned by your university and controlled by its IT department, e.g. with Jamf). **Don't continue with this guide.** Installing macFUSE needs lowered startup security and an approved kernel extension, which a managed Mac usually blocks, and changing them without permission breaks IT rules.
  - **If you want CVMFS**, ask IT. What to tell them: **macFUSE** (macfuse.github.io) is a widely used open-source file-system extension for macOS (used by e.g. Cryptomator and VeraCrypt). **CVMFS** (CernVM-FS, cernvm.cern.ch) is CERN's read-only software-distribution file system, used across particle physics (CERN, Fermilab, the LHC computing grid); it only downloads files over HTTP. What's needed: Reduced Security with "Allow user management of kernel extensions from identified developers" (Recovery, [Allow kernel extensions](#allow-kernel-extensions-once)), and the macFUSE kernel extension approved (developer Benjamin Fleischer; IT can look up the Team ID in Jamf or from the installed extension). Version: macFUSE 5.1.3 ([Install macFUSE](#install-macfuse) explains why).

Also check for leftover configuration profiles:

```bash
sudo profiles list
```

It asks for your Mac login password first.

**You should see** `There are no configuration profiles installed in the system domain`. If profiles are listed instead, mention them to IT before continuing.

### Apple's command-line tools

These provide the compiler and `git`.

```bash
xcode-select --install
```

**You should see** either a pop-up window asking to install the tools (click **Install** and wait), or the message `command line tools are already installed`. Both are fine.

### Disk space

```bash
df -h ~
```

**You should see** a line with an **Avail** column. You need at least **30 GB** free (shown as `30Gi` or more).

---

## Install the CVMFS client

CVMFS needs **macFUSE**, which lets programs provide file systems on macOS. macFUSE uses a **kernel extension**, which an Apple Silicon Mac only loads after you allow it in a one-off restart into Recovery mode ([Allow kernel extensions](#allow-kernel-extensions-once)). After that, it's two ordinary installers.

### Allow kernel extensions (once)

Choose the tab for your Mac ([macOS version and chip](#macos-version-and-chip) told you which you have).

::::{tab-set}
:::{tab-item} Apple Silicon (M1, M2, M3, M4…)
```{warning} Read this first
You won't be able to see this guide while the Mac is in Recovery mode. **Before you start, open this guide on your phone** (or another computer), or write the steps down.
```

This lowers one macOS security setting so that kernel extensions from identified developers (like macFUSE) can be approved.

1. Save your work and **shut down** the Mac (Apple menu → Shut Down).
2. **Wait 10–15 seconds** after the screen goes dark (pressing too soon may not register). Then press and **hold** the power button until you see **"Loading startup options"**. Release it.
3. Click **Options**, then **Continue**. If you see **"Select a user you know the password for"**, choose **your own account** (there may be others, e.g. an IT administrator account), click **Next**, and enter your Mac login password.
4. A window opens with **four choices**: Restore from Time Machine, Reinstall macOS, Web Browser and Disk Utility. **Don't pick any of them, and don't click Continue** (that would start whichever is highlighted, usually the Time Machine restore). Instead, go to the **menu bar at the very top of the screen**, above that window (move the pointer to the top edge if you can't see it), and choose **Utilities → Startup Security Utility**.
5. A window shows your system disk (usually **Macintosh HD**). If it says **"This disk is encrypted. It must be unlocked to set a security policy"** (it will if FileVault is on, which is normal), click **Unlock…**. In the window that opens, check the **User** dropdown shows **your own account** (it may default to another one) and switch it if needed, enter your **Mac login password**, leave "Remember this password in my keychain" unticked, and click **Unlock**. Then click **Security Policy…**, which appears in its place.
6. Choose **Reduced Security**, then **tick the box underneath it: "Allow user management of kernel extensions from identified developers"**. Choosing Reduced Security alone is **not enough**; the tick box is what macFUSE needs. Leave **"Allow remote management of kernel extensions and automatic software updates" unticked** (that's for organisations managing Macs remotely), and leave "Allow accessories to connect" as it is. Click **OK**.
   A box **"Recovery is trying to change system settings"** asks for an administrator's name and password. Again, switch the name to **your own account** if it shows another one, enter your password, and click **OK**.
7. Apple menu → **Restart**.
8. **Check it worked**, after logging in again:
   ```bash
   sudo bputil -d | grep -iE "security mode|kext"
   ```
   **You should see** `Security Mode: Reduced` **and** `3rd Party Kexts Status: Enabled`. If the kexts line says `Disabled`, the tick box in step 6 wasn't saved: go back into Recovery and tick it.
:::
:::{tab-item} Intel
**Skip this step.** Intel Macs don't need it: go straight to [Install macFUSE](#install-macfuse).
:::
::::

### Install macFUSE

**Use macFUSE 5.1.3, not the latest version.** From macFUSE 5.3.3 onwards, CVMFS (up to at least 2.14.2) mounts the repositories and then crashes immediately, leaving empty folders under `/cvmfs`. The CVMFS team have fixed this (<https://github.com/cvmfs/cvmfs/pull/4597>, merged November 2026) but the fix isn't in a released version yet. Once a CVMFS release includes it, the latest macFUSE will be fine again.

**If you already installed a newer macFUSE**, uninstall it first: run `open /Library/Filesystems/macfuse.fs/Contents/Resources/uninstall_macfuse.app`, confirm, enter your password, and check that `ls /Library/Filesystems/` no longer lists `macfuse.fs`. No Recovery visit is needed; [Allow kernel extensions](#allow-kernel-extensions-once) stays done.

1. Download macFUSE 5.1.3 (it supports macOS 26) in Terminal:
   ```bash
   cd ~/Downloads
   curl -fLO https://github.com/macfuse/macfuse/releases/download/macfuse-5.1.3/macfuse-5.1.3.dmg
   ls -lh macfuse-5.1.3.dmg
   ```
   **You should see** a file of about 13 MB.
2. Open it with `open macfuse-5.1.3.dmg`, then double-click **Install macFUSE**. Click through the installer. **If macFUSE ever offers to update itself, decline** (see above).
3. macOS shows a few pop-ups. They're all expected:
   - **"System Extension Updated"** and **"System Extension Blocked … signed by 'Benjamin Fleischer'"** (macFUSE's developer): click **Open System Settings**.
   - **"App Background Activity: Software from 'Benjamin Fleischer' can run in the background"**: just information, nothing to do.

   In **System Settings → Privacy & Security**, scroll down to **Security**. You'll see **"Some system software requires your attention before it can be used"**. Click **Details…**: a list of blocked developers appears, with a switch for each. Make sure **Benjamin Fleischer** is switched on (if **Apple Inc. – Updated** is also listed, leave it on too; that's Apple's own software), then click **OK** and enter your password.

   If you see **"Your current security settings prevent the installation of system extensions"** instead, [Allow kernel extensions](#allow-kernel-extensions-once) isn't complete: run the check at the end of that section.
4. Restart when asked.

### Install CVMFS

Download the CVMFS installer in Terminal (downloading this way avoids a signature warning), then open it:

::::{tab-set}
:::{tab-item} Apple Silicon (M1, M2, M3, M4…)
```bash
cd ~/Downloads
curl -O https://ecsft.cern.ch/dist/cvmfs/cvmfs-2.13.3/cvmfs-2.13.3.macfuse.silicon.pkg
open cvmfs-2.13.3.macfuse.silicon.pkg
```
:::
:::{tab-item} Intel
```bash
cd ~/Downloads
curl -O https://ecsft.cern.ch/dist/cvmfs/cvmfs-2.13.3/cvmfs-2.13.3.macfuse.intel.pkg
open cvmfs-2.13.3.macfuse.intel.pkg
```
:::
::::

**Use 2.13.3 (or newer), not 2.12.0.** On macOS 26 with macFUSE 5, CVMFS 2.12.0 mounts the repositories and then crashes straight away (the folders under `/cvmfs` are empty). To see which versions exist: `curl -s https://ecsft.cern.ch/dist/cvmfs/ | grep -o 'cvmfs-2\.[0-9.]*/' | sort -uV | tail -3`.

**You should see** the macOS installer open. Click through it. Its last page ("The installation was completed successfully") lists example `mkdir`/`mount` commands for CERN's `sft.cern.ch` repository: **ignore these**, because `mount_cvmfs.sh` ([Mount the repositories](#mount-the-repositories)) does the equivalent for the DUNE repositories. Then click Close, then **restart** the Mac. After logging in, **open a new Terminal window**: windows opened before the install don't know the new `cvmfs2` and `cvmfs_config` commands.

### Check the installation

macFUSE only loads when something needs it, so first ask it to load, then look for it:

```bash
ls /Library/Filesystems/
sudo /Library/Filesystems/macfuse.fs/Contents/Resources/load_macfuse
kmutil showloaded 2>/dev/null | grep -i fuse
cvmfs2 --version
```

**You should see:**
1. `macfuse.fs` in the list.
2. Nothing (or a short message) from the load command.
3. A line containing `io.macfuse.filesystems.macfuse` and `(5.1.3)`: macFUSE is approved and working. (A line `No variant specified, falling back to release` before it is normal.)
4. A version line such as `CernVM-FS version 2.13.3`: CVMFS is installed.

### Other routes (not used here)

- CVMFS can also be installed with Homebrew, using **FUSE-T** instead of macFUSE. That avoids [Allow kernel extensions](#allow-kernel-extensions-once), but the CVMFS team call it **experimental**.
- macFUSE also has a newer mode that needs no kernel extension (FSKit, macOS 15.4 and later). CVMFS support for it is still being developed, so these guides use the standard route.

### On Linux instead

Follow the "Linux" tab of the CVMFS quick start (<https://cvmfs.readthedocs.io/en/stable/cpt-quickstart/>): install with `apt` or `yum`, then run `sudo cvmfs_config setup`. Linux mounts repositories automatically, so under [Mount the repositories](#mount-the-repositories) you can skip `mount_cvmfs.sh`. [Your settings file](#your-settings-file), [Check the settings](#check-the-settings) and [Test](#test) are the same.

---

## Configure CVMFS for DUNE

### Basic setup

```bash
sudo cvmfs_config setup
ls -ld /cvmfs
```

**What this does:** creates the `/cvmfs` folder (on macOS, a link to `/Users/Shared/cvmfs`) and the basic configuration.
**You should see** a few "cleaning up legacy …" lines (normal; it may also say `configuration already points to /usr/local/etc/cvmfs` — on macOS the settings live there, and `/etc/cvmfs` is a link to it), then a line ending in `/cvmfs -> /Users/Shared/cvmfs`.

### Your settings file

DUNE work needs two repositories: `dune.opensciencegrid.org` (DUNE software) and `larsoft.opensciencegrid.org` (LArSoft software and data, including particle-ID templates). Both are run by the **Open Science Grid (OSG)**. CVMFS also mounts one **configuration repository** first, which tells it how to reach the others. Which one depends on where you are, so choose your tab:

::::{tab-set}
:::{tab-item} In Europe (e.g. the UK, CERN)
Use CERN's configuration repository, `cvmfs-config.cern.ch`. The CVMFS installer already includes everything needed for it, including the OSG signing key.

This writes the settings file `/etc/cvmfs/default.local`. Copy this whole block, paste it into Terminal, and press Return:

```bash
sudo tee /etc/cvmfs/default.local > /dev/null <<'CONF'
# Repositories this laptop uses (the configuration repository first)
CVMFS_REPOSITORIES=cvmfs-config.cern.ch,dune.opensciencegrid.org,larsoft.opensciencegrid.org
# A single laptop, not a cluster: connect directly, no site proxy
CVMFS_CLIENT_PROFILE=single
CVMFS_HTTP_PROXY=DIRECT
# Maximum cache size in MB (10 GB)
CVMFS_QUOTA_LIMIT=10000
CONF
```
:::
:::{tab-item} Outside Europe (e.g. Fermilab, US)
Use the OSG's configuration repository, `config-osg.opensciencegrid.org`, which points your laptop to nearby US servers.

**First**, write the settings file `/etc/cvmfs/default.local`. Copy this whole block, paste it into Terminal, and press Return:

```bash
sudo tee /etc/cvmfs/default.local > /dev/null <<'CONF'
# Repositories this laptop uses (the configuration repository first)
CVMFS_REPOSITORIES=config-osg.opensciencegrid.org,dune.opensciencegrid.org,larsoft.opensciencegrid.org
# A single laptop, not a cluster: connect directly, no site proxy
CVMFS_CLIENT_PROFILE=single
CVMFS_HTTP_PROXY=DIRECT
# Maximum cache size in MB (10 GB)
CVMFS_QUOTA_LIMIT=10000
CONF
```

**Then** add the OSG's own configuration. This downloads it from GitHub and copies it into place; its file `60-osg.conf` makes `config-osg.opensciencegrid.org` the configuration repository instead of CERN's:

```bash
git clone https://github.com/opensciencegrid/cvmfs-config-osg.git /tmp/cvmfs-config-osg
sudo mkdir -p /etc/cvmfs/default.d /etc/cvmfs/config.d /etc/cvmfs/keys/opensciencegrid.org
sudo install -m 444 /tmp/cvmfs-config-osg/60-osg.conf /etc/cvmfs/default.d/
sudo install -m 444 /tmp/cvmfs-config-osg/config-osg.opensciencegrid.org.conf /etc/cvmfs/config.d/
sudo install -m 444 /tmp/cvmfs-config-osg/opensciencegrid.org.pub /etc/cvmfs/keys/opensciencegrid.org/
rm -rf /tmp/cvmfs-config-osg
ls /etc/cvmfs/default.d /etc/cvmfs/config.d /etc/cvmfs/keys/opensciencegrid.org
```

**You should see** `60-osg.conf` among the files in `default.d`, `config-osg.opensciencegrid.org.conf` in `config.d`, and `opensciencegrid.org.pub` in the keys folder.
:::
::::

**Moving between Europe and the US** (e.g. a trip to Fermilab): the Europe settings still work in the US, just with more distant servers, so you don't have to change anything. To switch properly, follow the other tab, then restart the Mac and mount again ([Mount the repositories](#mount-the-repositories)). (Going back to Europe after the OSG tab: also remove its file with `sudo rm /etc/cvmfs/default.d/60-osg.conf`.)

### Check the settings

```bash
cat /etc/cvmfs/default.local
```

**You should see** the seven lines (three comments, four settings) printed back, with your configuration repository first on the `CVMFS_REPOSITORIES` line.

---

## Mount the repositories

macOS doesn't mount CVMFS repositories automatically, so they're mounted by hand, the OSG config repository first. The script in this folder does all three:

```bash
cd ~/github/DUNE-local
sudo ./mount_cvmfs.sh
```

(If you keep this folder somewhere other than `~/github/DUNE-local`, `cd` there instead; see [How things are laid out](README.md#how-things-are-laid-out) in the README.)

**You should see** three `mounted:` lines. The first is your configuration repository (`cvmfs-config.cern.ch` in Europe, `config-osg.opensciencegrid.org` outside Europe):
```text
mounted:         cvmfs-config.cern.ch
mounted:         dune.opensciencegrid.org
mounted:         larsoft.opensciencegrid.org
```

The first mount of each repository can take a few minutes while CVMFS finds a server and downloads its index, so wait before deciding it's stuck. If you see a (possibly jumbled) warning `fuse: forking a threaded process is unsafe`, your macFUSE is too new: see [Install macFUSE](#install-macfuse). If a repository is already mounted, the script says `already mounted:` instead.

**Disk icons on the desktop:** each mounted repository also appears on your desktop (and in the Finder sidebar) like a disk. **Don't eject them**: that unmounts CVMFS (run `sudo ./mount_cvmfs.sh` again if you do). To hide them, go to Finder → Settings → General and untick **Connected servers** (and **External disks** if they still show).

**Important:** mounts disappear when the Mac restarts. After every restart, repeat this step (the `cd` line, then `sudo ./mount_cvmfs.sh`).

---

## Test

```bash
ls /cvmfs/dune.opensciencegrid.org/
ls -lh /cvmfs/larsoft.opensciencegrid.org/products/larsoft_data/v1_02_02/ParticleIdentification/dEdxrestemplates.root
```

**You should see:**
1. The first time, a pop-up: **"Terminal" would like to access files on a network volume.** Click **Allow** (CVMFS looks like a network drive to macOS; it asks once per app).
2. A list of folders: `dscs  dune-spack  dunedaq  dunend  products  spack`. The first listing can take several seconds while it downloads the catalogue.
3. One file of about 25 kB, dated 2012. This is the particle-ID template that PandoraOuterface uses. **If this line works, CVMFS is ready.** (Don't use `cvmfs_config probe` on macOS: it can report `Failed` misleadingly.)

---

## If something goes wrong

| What you see | What to try |
|---|---|
| `Fuse not loaded` | macFUSE isn't running (it doesn't start by itself after a restart). The script loads it for you; if it still fails, run `sudo /Library/Filesystems/macfuse.fs/Contents/Resources/load_macfuse` and check `kmutil showloaded \| grep -i fuse` shows `io.macfuse.filesystems.macfuse`. If loading is refused, redo [Allow kernel extensions](#allow-kernel-extensions-once) and [Install macFUSE](#install-macfuse) (Reduced Security and the Privacy & Security approval) |
| `CVMFS_HTTP_PROXY required` | The line `CVMFS_HTTP_PROXY=DIRECT` is missing from `/etc/cvmfs/default.local`. Redo [Your settings file](#your-settings-file) with the block exactly as shown, then run `sudo ./mount_cvmfs.sh` again |
| A (jumbled) warning `fuse: forking a threaded process is unsafe, the child may crash or deadlock` during mounting | Your macFUSE is 5.3.3 or newer. The mounts will look fine but vanish immediately. Uninstall it and install 5.1.3 ([Install macFUSE](#install-macfuse)), restart, mount again |
| `sudo cvmfs_config chksetup` says `FUSE-T is not installed` / `go-nfsv4` missing | A known bug in CVMFS 2.12.0's checker; ignore it (fixed in 2.13). |
| Mounts report `mounted:` but `ls /cvmfs/dune.opensciencegrid.org/` is empty, or the template file in [Test](#test) can't be found | The CVMFS program crashed after mounting. Check with `log show --last 15m --predicate 'process == "cvmfs2"' \| tail -30` (look for `crash cleanup handler`). Usually this is the macFUSE problem in [Install macFUSE](#install-macfuse) (check `kmutil showloaded \| grep -i fuse` shows 5.1.3). With CVMFS 2.12.0, also install 2.13.3 ([Install CVMFS](#install-cvmfs)). |
| `FAILED` from `mount_cvmfs.sh` | Check your internet connection. Run `sudo cvmfs_config chksetup` and read its messages. Outside Europe, make sure the OSG configuration files were listed ([Your settings file](#your-settings-file), Outside Europe tab). |
| "System Extension Blocked" | System Settings → Privacy & Security → **Allow**, then restart. |
| `profiles` shows the laptop is managed | Stop and ask IT ([Is your laptop managed…](#is-your-laptop-managed-by-your-university-or-employer)). |
| `kextstat \| grep -i fuse` prints nothing | macFUSE isn't loaded: check [Allow kernel extensions](#allow-kernel-extensions-once) was saved, and that you clicked **Allow** in [Install macFUSE](#install-macfuse). |
| `command not found: cvmfs_config` | The CVMFS installer didn't finish. Repeat [Install CVMFS](#install-cvmfs). |

To unmount everything: `sudo umount /cvmfs/*`.

## Sources

- CVMFS quick start (install, macOS mounting): <https://cvmfs.readthedocs.io/en/stable/cpt-quickstart/>
- OSG configuration steps, adapted from the LIGO computing guide: <https://computing.docs.ligo.org/guide/cvmfs/>
- DUNE and LArSoft repositories need `config-osg.opensciencegrid.org`: <https://cernvm-forum.cern.ch/t/cvmfs-mount-failed/470>
- Each repository needs its own `mkdir` and `mount` on macOS: <https://cernvm-forum.cern.ch/t/missing-pieces-from-documentation-for-macos/428>
- macFUSE: <https://macfuse.github.io>
