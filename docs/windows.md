# Windows 11 workstation

How to turn a fresh Windows 11 install into a development machine that
matches the macOS and Linux hosts. The short version:

1. **Do the dev work in WSL2.** Repos, Node, pnpm, git, and zsh live in Ubuntu
   on ext4, and the existing dotfiles install there unchanged.
2. **Run GUI apps and editors on Windows.** winget installs them from one
   declarative file, [`windows/configuration.dsc.yaml`](../windows/configuration.dsc.yaml).
3. **Debloat with Win11Debloat**, pinned and hash-checked, using registry
   tweaks it can undo. Leave Windows Update, Defender, and the Store alone.

> **Status: untested.** No Windows machine was available while this was
> written. The scripts are parsed and linted with PowerShell 7 and
> PSScriptAnalyzer on macOS, and every package ID was checked against
> `microsoft/winget-pkgs`, but nothing here has run on Windows yet. The
> [Unverified](#unverified) section lists the open questions. Expect to fix
> something on the first real run.

## Quick start

From a normal (non-admin) PowerShell prompt on a fresh Windows 11 22H2+
install:

```powershell
winget install --id Git.Git --exact --source winget
# Open a new terminal so git is on PATH.
git clone https://github.com/vinnymac/dotfiles $env:USERPROFILE\dotfiles
cd $env:USERPROFILE\dotfiles
powershell -ExecutionPolicy Bypass -File .\windows\bootstrap.ps1 -Debloat
```

The script elevates only the steps that need it, and each of those shows a
UAC prompt. Re-running it is safe: every step checks state first, and files
it would overwrite are kept as `.bak-<timestamp>` copies. Then:

1. Reboot if WSL or Developer Mode was just enabled.
2. Open Ubuntu once to create the Linux user, then inside it:
   ```bash
   git clone https://github.com/vinnymac/dotfiles ~/Sites/vinnymac/dotfiles
   cd ~/Sites/vinnymac/dotfiles && ./install.sh
   ```
3. Sign in to `gh`, Bitwarden (turn on its SSH agent), and Tailscale.
4. In Windows Terminal, make PowerShell 7 the default profile and set the
   font to JetBrainsMono Nerd Font.

| File | Installed to | Purpose |
| --- | --- | --- |
| [`windows/bootstrap.ps1`](../windows/bootstrap.ps1) | (run in place) | Orchestrates everything below |
| [`windows/configuration.dsc.yaml`](../windows/configuration.dsc.yaml) | (run by `winget configure`) | Apps, Developer Mode, long paths, Explorer settings |
| [`windows/profile.ps1`](../windows/profile.ps1) | `Documents\PowerShell\Microsoft.PowerShell_profile.ps1` | PowerShell 7 profile; mirrors `.aliases` |
| [`windows/windows.gitconfig`](../windows/windows.gitconfig) | `%USERPROFILE%\.config\git\config` | `autocrlf=false`, `longpaths`, Windows OpenSSH |
| [`windows/.wslconfig`](../windows/.wslconfig) | `%USERPROFILE%\.wslconfig` | WSL2 VM memory, networking, disk |

`windows/` is outside `config/deploy.list`, so `install.sh` never copies it
into a Linux or macOS home.

## Debloat and privacy

| | [Win11Debloat](https://github.com/Raphire/Win11Debloat) | [winutil](https://github.com/ChrisTitusTech/winutil) | [O&O ShutUp10++](https://www.oo-software.com/en/shutup10) |
| --- | --- | --- | --- |
| Source | Open (MIT) | Open (MIT) | Closed, freeware |
| Scriptable | Yes: one switch per tweak, `-Silent`, `-Config` | Presets and JSON exports, mostly GUI-driven | GUI; config import/export |
| Undo | Each tweak is a `.reg` file with a matching undo file; restore point; registry backup since 2026.05 | Per-tweak "undo" in the GUI; restore point | Per-setting toggle back; restore point |
| Scope | Privacy, ads, AI features, app removal, Explorer/taskbar | Everything: tweaks, app installer, Windows Update policy, services | Privacy settings only |

**Recommendation: Win11Debloat.** Its tweaks are named command-line
switches, so the exact set lives in version control (`$DebloatArguments` in
`bootstrap.ps1`). Each switch maps to a `.reg` file with an undo twin. The
bootstrap pins a release and checks its SHA-256, so a compromised or changed
upstream fails loudly instead of running.

winutil is good, but its curated presets bundle changes this setup avoids:
the "Standard" preset sets many services to Manual, and the "Advanced"
tweaks remove Edge and OneDrive and disable IPv6, Teredo, and reserved
storage. It also overlaps winget as an installer. O&O ShutUp10++ makes a
good second opinion. Run it once after the bootstrap to see what is still
on, and change things by hand only if you have a reason.

### Applied

Run by `bootstrap.ps1 -Debloat`. Flag names are from the
[Win11Debloat CLI reference](https://github.com/Raphire/Win11Debloat/wiki/Command%E2%80%90line-Interface):

- **Safety:** `-CreateRestorePoint`.
- **Telemetry and ads:** `-DisableTelemetry`, `-DisableSuggestions`,
  `-DisableLockscreenTips`, `-DisableBing`, `-DisableStoreSearchSuggestions`,
  `-DisableSettings365Ads`, `-DisableEdgeAds`, `-DisableStartRecommended`,
  `-DisableStartPhoneLink`, `-DisableWidgets`.
- **AI features:** `-DisableCopilot`, `-DisableRecall`,
  `-DisableAISvcAutoStart`, `-DisableEdgeAI`, `-DisableNotepadAI`,
  `-DisablePaintAI`. The coding agents run in the terminal; the OS-level
  ones only add noise and background services.
- **Behavior:** `-PreventUpdateAutoReboot` (updates still install, but a
  reboot never kills a running dev server), `-DisableFastStartup` (fast
  startup hibernates the kernel session, so "Shut down" is not a clean
  boot; a real restart clears driver and network state), `-DisableModernStandbyNetworking`,
  `-EnableEndTask`.
- **Explorer:** `-ShowKnownFileExt`, `-ShowHiddenFolders`.
- **Apps:** `-RemoveApps` with the release's default list: Clipchamp, the
  Bing apps, the Copilot app, Teams (personal), To Do, Feedback Hub, Dev
  Home, Solitaire, and preinstalled third-party promos. The Store and
  Windows Terminal are **not** on that list.

### Avoided

| Tweak | Why not |
| --- | --- |
| Remove the Microsoft Store or App Installer | winget ships inside App Installer and uses the `msstore` source. |
| `-ForceRemoveEdge` (or winutil's Remove Edge) | WebView2 apps and Playwright's `msedge` channel depend on it. Win11Debloat itself marks it not recommended. |
| Disabling Windows Update, Defender, or SmartScreen | Security baseline. Make Defender fast with a Dev Drive instead (below). |
| `-DisableDriverUpdates` | Drivers then go stale silently. |
| `-DisableBitlockerAutoEncryption`, winutil's BitLocker disable | A laptop should stay encrypted. |
| winutil "Services: set to Manual" | Broad service changes with little gain and odd breakage. |
| Disabling IPv6 or Teredo | Breaks IPv6-only and dual-stack networks for no measurable gain. Microsoft advises against it: "some Windows components might not function" ([guidance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/configure-ipv6-in-windows)). |
| Disabling reserved storage, search indexing, or hibernation | Reserved storage protects updates. The indexer backs Start search. These are placebo for a dev box. |
| Gaming tweaks (`-RemoveGamingApps`, `-DisableDVR`, Game Bar) | Out of scope. |
| `-DisableDeliveryOptimization` | Optional. It only matters on metered or shared networks. |

To revert, use **Restore backup** in Win11Debloat's GUI, or the restore
point it creates.

## Package management: winget

**Primary: winget.** It is built into Windows 11, needs no bootstrap, and
installs from both the community repository and the Store. It also has a
declarative, idempotent format:
[`winget configure`](https://learn.microsoft.com/en-us/windows/package-manager/winget/configure)
applies a [WinGet Configuration](https://learn.microsoft.com/en-us/windows/package-manager/configuration/)
file (DSC YAML) that installs packages and sets OS settings such as Developer
Mode and long paths. Resources that need admin share one UAC prompt. It needs
winget 1.6.2631 or newer. Every tool this setup needs has a winget package.

- **Scoop:** a fallback for portable CLI tools that winget lacks. Its
  installs are per-user and need no admin. It is not needed today. mise's
  docs note the Scoop shim does not add mise's shims directory to PATH.
- **Chocolatey:** skip it. It is a third package database with admin-wide
  installs and community packages that often wrap the same upstream
  installers winget uses.

Language runtimes do not come from any of these. mise owns them, as on
every other host.

## Where the dev environment lives: WSL2

**Recommendation: repos, Node, pnpm, git, and the shell live in WSL2 (Ubuntu),
on its ext4 disk under `~/Sites`.** Windows runs the GUI layer: terminal,
editors, browsers, Bitwarden, Everything.

Why:

- **Filesystem speed.** `node_modules` means hundreds of thousands of small
  files. On ext4 inside WSL that is about as fast as Linux. Microsoft's
  guidance is to keep files on the filesystem of the tools you use, so
  Linux tools want `~/project`, not `/mnt/c/...`
  ([WSL filesystems](https://learn.microsoft.com/en-us/windows/wsl/filesystems)).
  Reaching across the boundary in either direction (`/mnt/c` from Linux,
  `\\wsl$` from Windows) is the slow path.
- **Parity.** CI, Vercel, and Supabase run Linux. Native Windows changes
  path separators, case sensitivity, line endings, symlinks, and the 260
  character path limit. Each of those is a class of "works on my machine"
  bug.
- **Zero porting.** `install.sh`, `.shellrc`, `.aliases`, `.gitconfig`,
  `.tmux.conf`, and mise all apply unchanged.
- **Containers.** Supabase's local stack runs in Docker, and the Docker
  options on Windows all run Linux containers in a VM.

Editors connect into WSL: Zed has
[WSL remoting](https://zed.dev/docs/windows), and VS Code has the WSL
extension. Claude Code and Codex install inside WSL like on Linux.

**Native Windows is still set up**, because it costs little and covers the
cases where WSL does not fit: Windows-only tools, quick scripts, and
running Claude Code or Codex against a Windows checkout. Both have native
Windows builds
([Claude Code](https://code.claude.com/docs/en/setup),
[Codex](https://developers.openai.com/codex/windows)). Claude Code uses Git
Bash from Git for Windows if present. On native Windows:

### Dev Drive for native repos and caches

A [Dev Drive](https://learn.microsoft.com/en-us/windows/dev-drive/) is a ReFS
volume (minimum 50 GB) on which Defender runs in **performance mode**:
scans happen after the file opens instead of blocking it. Microsoft
describes this as the secure alternative to folder exclusions. Create one
in Settings > System > Storage > Disks & volumes, either as a partition
(fastest) or a VHDX (resizable). Put native Windows repos and package
caches on it:

```powershell
# Admin prompt. Example drive letter D:.
setx /M npm_config_cache D:\packages\npm
# pnpm keeps one store per drive and hard-links from it,
# so repos on D: should use a store on D:.
```

Leave Defender's real-time protection on: performance mode requires it.
Avoid folder exclusions; they turn scanning off for that folder entirely,
and malware drops into node_modules too. WSL gets nothing from a Dev Drive.
Its files live in an ext4 VHDX.

### Line endings

The Git for Windows installer defaults to `core.autocrlf=true` in the
system config, which rewrites files to CRLF on checkout. Prettier (LF by
default since 2.0), shell scripts, and Docker builds all break on CRLF.
`windows/windows.gitconfig` sets `core.autocrlf=false` globally, so files
check out byte-for-byte as committed.

Each repo should also pin line endings itself, because `.gitattributes`
overrides every clone's `core.autocrlf`
([GitHub docs](https://docs.github.com/en/get-started/git-basics/configuring-git-to-handle-line-endings),
[Prettier docs](https://prettier.io/docs/options#end-of-line)):

```gitattributes
* text=auto eol=lf
*.{cmd,bat} text eol=crlf
*.png binary
```

### Long paths

Windows limits paths to 260 characters unless two things are true: the
`LongPathsEnabled` registry value is 1 **and** the program opts in with a
`longPathAware` manifest
([docs](https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation)).
The DSC file sets the registry value (`EnableLongPathSupport`), and
`windows.gitconfig` sets `core.longpaths=true` for git. Node handles long
paths. Some older tools still fail on deep `node_modules`, which is one
more reason to keep repos in WSL.

## Tooling

| Need | Choice | Notes |
| --- | --- | --- |
| Terminal | Windows Terminal | Default profile PowerShell 7; Ubuntu profile added by WSL |
| Shell (native) | PowerShell 7 + `windows/profile.ps1` | Windows PowerShell 5.1 stays for system scripts only |
| Prompt | Starship (optional) | Same prompt in pwsh and zsh; profile skips it if missing |
| File search | Everything 1.4 + Command Palette extension | See below |
| Launcher | PowerToys Command Palette | Successor to PowerToys Run |
| Runtimes | mise | Same `~/.config/mise/config.toml` as other hosts |
| Editors | Zed, VS Code | Both remote into WSL |
| Agents | Claude Code, Codex | Native builds on Windows; Linux builds in WSL |
| Secrets, SSH | Bitwarden desktop + `bw` CLI | SSH agent below |
| Containers | Docker Engine in WSL | See below |
| Elevation | `sudo` for Windows | Settings > System > Advanced; inline mode is closest to Unix |

**Everything and the launcher.** Everything indexes NTFS volumes in seconds
and searches instantly; Windows Search does not come close. PowerToys
[Command Palette](https://learn.microsoft.com/en-us/windows/powertoys/command-palette/overview)
is the successor to PowerToys Run. The
[EverythingCmdPal](https://github.com/lin-ycv/EverythingPowerToys) extension
(`lin-ycv.EverythingCmdPal`, for Everything 1.4) adds Everything results to
it. The older PowerToys Run plugin from the same author has stopped
updating, so the DSC file installs the Command Palette extension. If you
move to Everything 1.5 alpha, switch to `lin-ycv.EverythingCmdPal3`.

**mise on Windows.** mise runs natively
([FAQ](https://mise.jdx.dev/faq.html)) and reads the same
`%USERPROFILE%\.config\mise\config.toml`. The profile activates it with
`mise activate pwsh` ([shell setup](https://mise.jdx.dev/shell-setup.html)).
For cmd.exe and GUI apps, add the shims directory to the user PATH:

```powershell
$shims = (mise doctor --json | ConvertFrom-Json).dirs.shims
```

asdf plugins do not run on native Windows. node and bun are mise core
plugins; pnpm resolves through aqua and yarn through a vfox plugin first
([registry](https://github.com/jdx/mise/tree/main/registry)). Whether
`mise install` succeeds for all four on Windows is untested.

**SSH: Bitwarden agent (default) or Windows OpenSSH agent.** Both serve the
same named pipe, so only one can run. The
[Bitwarden SSH agent](https://bitwarden.com/help/ssh-agent/) keeps keys in
the vault and asks before each use. On Windows it requires the "OpenSSH
Authentication Agent" service to be **Disabled**, which `bootstrap.ps1`
does by default. `-SshAgent OpenSSH` instead enables the Windows service
([key management](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh_keymanagement)).
In both cases, `core.sshCommand` points git at Windows' own `ssh.exe`, so
git uses the agent and not Git for Windows' bundled OpenSSH. Bitwarden also
supports SSH commit signing.

Inside WSL, the Linux `ssh` cannot reach the Windows pipe directly. Either
use a separate key in WSL, or bridge the pipe (`npiperelay.exe` + `socat`).
The bridge is not set up here.

**Containers.** Docker Desktop is free only for businesses under 250
employees **and** under $10M revenue, and for personal, education, and
non-commercial open-source use
([license](https://docs.docker.com/subscription/desktop-license/)).
The default here is Docker Engine installed inside WSL's Ubuntu: no
license question, no extra VM, and the same setup as Linux hosts. If the
license fits and you want the GUI, install `Docker.DockerDesktop` (its WSL
backend shares the engine with distros). Alternatives with no license
question are Rancher Desktop (`SUSE.RancherDesktop`) and Podman Desktop
(`RedHat.Podman-Desktop`). The Supabase CLI documents both as
Docker-compatible.

## How the repo maps to Windows

**Inside WSL:** everything, unchanged. Clone into `~/Sites/vinnymac/dotfiles`
and run `./install.sh`. The installer's Linux path covers it.

**Native Windows:**

| Repo file | Native Windows equivalent |
| --- | --- |
| `.gitconfig` | Copied as is. `windows/windows.gitconfig` layers Windows settings in the XDG global file, so the shared file stays byte-identical. The `[include]` for `macos.gitconfig` is skipped silently because the file does not exist. |
| `.gitignore_global`, `.config/git/attributes` | Copied as is. |
| `.config/git/yarn-merge-driver.sh` | Copied. The driver runs `bash`, which resolves to Git Bash only if it is on PATH (see Unverified). |
| `config/mise/config.toml` | Seeded to `%USERPROFILE%\.config\mise\config.toml` if missing, like `install.sh`. |
| `.aliases`, `.shellrc`, `.exports` | Rewritten in PowerShell as `windows/profile.ps1` (table below). |
| `.extra` | `~/.extra.ps1`, dot-sourced last by the profile. Never committed. |
| `.bash_profile`, `.zshrc`, `.tmux.conf`, `.vimrc` | WSL only. |
| `.editorconfig` | Read by editors per repo; no change. |

`windows/profile.ps1` covers the parts of `.aliases` that make sense in
PowerShell:

| `.aliases` | Profile | Notes |
| --- | --- | --- |
| `ls`, `lsd`, `ll`, `lld`, `l` (eza) | Same names | Only when eza is installed |
| `cd` (zoxide + list) | `cd` | zoxide jump, then list the directory |
| `..`, `...`, `....` | Same | `.3`-`.6` dropped; PowerShell cannot name a function `.3` |
| `c`, `which`, `unixtime`, `mcd` | Same | |
| `pidport` | Same | `Get-NetTCPConnection` instead of `lsof` |
| `preview`, `batf` | Same | fzf + bat |
| `cfb`, `cpr`, `srpr`, `crpr` | Same | git + gh release flow |
| Ctrl+T, Ctrl+R (fzf) | PSFzf | Installed by the bootstrap |
| Prompt and env | Starship, zoxide, mise init; `GH_TELEMETRY`, `DO_NOT_TRACK` | |
| macOS-only (`f`, `trash`, `ql`, `update_credentials`, `claude` keychain wrapper) | Dropped | |

Git aliases need nothing: they live in `.gitconfig`.

The profile also respects the agent-shell guard from `.aliases`. When
`CLAUDECODE`, `CURSOR_EDITOR`, or `GITHUB_COPILOT_SHELL` is set, it skips
the aliases so agents get stock commands.

## chezmoi and secrets

If deploys move to chezmoi, this layout carries over. Files under `windows/`
become templates gated on `{{ if eq .chezmoi.os "windows" }}`, the profile
target becomes `Documents/PowerShell/Microsoft.PowerShell_profile.ps1`, and
`bootstrap.ps1` shrinks to "install winget packages, then `chezmoi init
--apply`". chezmoi itself is in the DSC file (`twpayne.chezmoi`).

For secrets, chezmoi's
[Bitwarden integration](https://www.chezmoi.io/user-guide/password-managers/bitwarden/)
supports `bw`, `bws` (Secrets Manager), and `rbw`. On native Windows use
`bw` or `bws`. `rbw` talks over a Unix socket, so use it inside WSL only.

## Unverified

Nothing below has run on Windows. In rough order of risk:

1. **First run of `bootstrap.ps1` and `winget configure`.** Untested end
   to end. In particular: whether every `WinGetPackage` resource installs
   without its own UAC prompt when the package installer is machine-scoped,
   and whether the `allowPrerelease` modules (`Microsoft.Windows.Developer`
   is published as alpha) resolve from the PowerShell Gallery.
2. **Win11Debloat under `-Silent`.** The switches and release hash were
   checked against the 2026.12.09 release source, not run.
3. **The yarn merge driver on native Windows.** `.gitconfig` runs `bash
   ~/.config/git/yarn-merge-driver.sh`. Git for Windows may not resolve
   `bash` or `~` the same way. It matters only for yarn.lock merges in
   native checkouts.
4. **Profile hook order.** Starship, zoxide, and mise all hook the
   prompt. The profile initializes them in that order, per zoxide's docs
   (zoxide wraps the existing `prompt` function), but the combination is
   untested.
5. **`.wslconfig` sizing.** `memory=16GB` and `processors=8` assume a 32 GB,
   8+ core machine. Adjust per host. `sparseVhd` applies only to newly
   created disks. For an existing distro run
   `wsl --manage Ubuntu --set-sparse true` (WSL 2.5+).
6. **mise backends on Windows.** See [Tooling](#tooling).
7. **O&O ShutUp10++ command-line use.** Not used by the bootstrap; its
   `/quiet` config import is undocumented on the official page.
