<#
.SYNOPSIS
  Set up a Windows 11 developer workstation from this dotfiles repo.

.DESCRIPTION
  Run from a normal (non-admin) Windows PowerShell or PowerShell 7 prompt:

    powershell -ExecutionPolicy Bypass -File .\windows\bootstrap.ps1 [-Debloat]

  The script runs as your user and elevates only the steps that need it:
  Win11Debloat, `winget configure` (one UAC prompt for its elevated
  resources), the ssh-agent service, and `wsl --install`. Each prompts UAC
  separately.

  Every step checks state first, so re-running is safe. Any failure stops
  the script ($ErrorActionPreference = 'Stop'; native exit codes are checked).

  Steps:
    1. Preflight: Windows 11 22H2+, winget 1.6.2631+, not elevated.
    2. Win11Debloat at a pinned, hash-checked release (only with -Debloat).
    3. winget configure windows\configuration.dsc.yaml: OS settings + apps.
    4. Native dotfiles: PowerShell profile, .gitconfig + Windows git config,
       .gitignore_global, mise config, .wslconfig.
    5. PowerShell modules (PSFzf).
    6. SSH agent: Bitwarden (default) or Windows OpenSSH.
    7. WSL with Ubuntu (skip with -SkipWsl).

  UNVERIFIED: written and linted on macOS with PowerShell 7 and
  PSScriptAnalyzer. It has not run on Windows yet.

.PARAMETER Debloat
  Run Win11Debloat with the tweak list in $DebloatArguments below.

.PARAMETER SshAgent
  'Bitwarden' disables the Windows OpenSSH agent service so the Bitwarden
  desktop agent can own the pipe. 'OpenSSH' enables and starts the service.

.PARAMETER SkipWsl
  Do not install WSL or a distro.

.PARAMETER WslDistro
  Distro name for `wsl --install`. `Ubuntu` tracks the latest LTS. Run
  `wsl --list --online` for the alternatives.
#>
[CmdletBinding()]
param(
  [switch]$Debloat,
  [ValidateSet('Bitwarden', 'OpenSSH')]
  [string]$SshAgent = 'Bitwarden',
  [switch]$SkipWsl,
  [string]$WslDistro = 'Ubuntu'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Pinned so a debloat run is reproducible. To upgrade, change both values
# together: the SHA256SUMS asset on the release page lists the hash.
$DebloatVersion = '2026.12.09'
$DebloatSha256 = '6bf14f2dbb1a243ced370064f99a7f5505a5b31f05c7e9903611e475d0e2ed45'

# Privacy and noise only. Everything here is a registry change that
# Win11Debloat can revert. docs/windows.md explains what is left out and why.
$DebloatArguments = @(
  '-Silent'
  '-CreateRestorePoint'
  '-RemoveApps'                   # the release's default list; Store and Terminal are not in it
  '-DisableTelemetry'
  '-DisableSuggestions'
  '-DisableLockscreenTips'
  '-DisableBing'
  '-DisableStoreSearchSuggestions'
  '-DisableSettings365Ads'
  '-DisableEdgeAds'
  '-DisableEdgeAI'
  '-DisableCopilot'
  '-DisableRecall'
  '-DisableAISvcAutoStart'
  '-DisableNotepadAI'
  '-DisablePaintAI'
  '-DisableWidgets'
  '-DisableStartRecommended'
  '-DisableStartPhoneLink'
  '-DisableModernStandbyNetworking'
  '-PreventUpdateAutoReboot'
  '-DisableFastStartup'
  '-EnableEndTask'
  '-ShowKnownFileExt'
  '-ShowHiddenFolders'
)

$RepoRoot = Split-Path -Parent $PSScriptRoot
$WindowsDir = $PSScriptRoot

# --- Helpers ---------------------------------------------------------------------

function Write-Step([string]$Message) {
  Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Note([string]$Message) {
  Write-Host "    $Message"
}

# Run a native command and throw if it exits non-zero. Windows PowerShell 5.1
# has no $PSNativeCommandUseErrorActionPreference, so check by hand.
function Invoke-Native {
  param(
    [Parameter(Mandatory)][string]$FilePath,
    [string[]]$ArgumentList = @()
  )
  & $FilePath @ArgumentList
  if ($LASTEXITCODE -ne 0) {
    throw "'$FilePath $($ArgumentList -join ' ')' exited with code $LASTEXITCODE."
  }
}

# Run a script block in an elevated Windows PowerShell. One UAC prompt per call.
# The child sets Stop and exits 1 on any error, so its exit code is trustworthy.
function Invoke-Elevated {
  param(
    [Parameter(Mandatory)][string]$Description,
    [Parameter(Mandatory)][scriptblock]$ScriptBlock
  )
  Write-Note "Elevating: $Description (expect a UAC prompt)"
  $wrapped = @"
`$ErrorActionPreference = 'Stop'
try {
$ScriptBlock
} catch {
  Write-Host `$_ -ForegroundColor Red
  Read-Host 'Elevated step failed. Press Enter to close'
  exit 1
}
exit 0
"@
  $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($wrapped))
  $process = Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -PassThru `
    -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded)
  if ($process.ExitCode -ne 0) {
    throw "Elevated step failed: $Description (exit code $($process.ExitCode))."
  }
}

# Pick up PATH changes from installers without opening a new shell.
function Update-SessionPath {
  $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
  $user = [Environment]::GetEnvironmentVariable('Path', 'User')
  $env:Path = "$machine;$user"
}

function Assert-Command([string]$Name) {
  if (-not (Get-Command -Name $Name -ErrorAction Ignore)) {
    throw "'$Name' is not on PATH. Open a new terminal and re-run, or install it first."
  }
}

# Copy a file into place. An existing, different file is kept as a timestamped
# .bak next to it, so the script never silently discards local edits.
function Install-File {
  param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$Destination
  )
  if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) {
    throw "Missing source file: $Source"
  }
  $parent = Split-Path -Parent $Destination
  if (-not (Test-Path -LiteralPath $parent)) {
    New-Item -ItemType Directory -Path $parent -Force | Out-Null
  }
  if (Test-Path -LiteralPath $Destination) {
    $same = (Get-FileHash -LiteralPath $Source).Hash -eq (Get-FileHash -LiteralPath $Destination).Hash
    if ($same) {
      Write-Note "unchanged  $Destination"
      return
    }
    $backup = "$Destination.bak-$(Get-Date -Format 'yyyyMMddHHmmss')"
    Copy-Item -LiteralPath $Destination -Destination $backup
    Write-Note "backed up  $Destination -> $backup"
  }
  Copy-Item -LiteralPath $Source -Destination $Destination -Force
  Write-Note "installed  $Destination"
}

# --- 1. Preflight ----------------------------------------------------------------

Write-Step 'Preflight'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  throw 'Run this from a normal (non-admin) prompt. It installs per-user files and elevates only the steps that need it.'
}

$build = [int](Get-CimInstance -ClassName Win32_OperatingSystem).BuildNumber
if ($build -lt 22621) {
  throw "Windows 11 22H2 (build 22621) or newer is required; this is build $build."
}

if (-not (Get-Command -Name winget -ErrorAction Ignore)) {
  throw 'winget is missing. Install or update "App Installer" from the Microsoft Store, then re-run.'
}
$wingetVersionText = (& winget --version).Trim().TrimStart('v')
$wingetVersion = [version]($wingetVersionText -replace '-.*$', '')
if ($wingetVersion -lt [version]'1.6.2631') {
  throw "winget $wingetVersionText is too old for 'winget configure' (needs 1.6.2631+). Update App Installer from the Microsoft Store."
}
Write-Note "Windows build $build, winget $wingetVersionText"

# --- 2. Debloat (opt-in) ---------------------------------------------------------

if ($Debloat) {
  Write-Step "Win11Debloat $DebloatVersion"
  $work = Join-Path $env:TEMP "Win11Debloat-$DebloatVersion"
  $zip = "$work.zip"
  $url = "https://github.com/Raphire/Win11Debloat/releases/download/$DebloatVersion/Win11Debloat.zip"
  Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
  $actual = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
  if ($actual -ne $DebloatSha256) {
    Remove-Item -LiteralPath $zip -Force
    throw "Win11Debloat.zip hash mismatch. Expected $DebloatSha256, got $actual."
  }
  if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
  Expand-Archive -LiteralPath $zip -DestinationPath $work
  $script = Join-Path $work "Win11Debloat-$DebloatVersion\Win11Debloat.ps1"
  if (-not (Test-Path -LiteralPath $script)) {
    throw "Win11Debloat.ps1 not found at $script; the release layout changed."
  }
  Get-ChildItem -LiteralPath $work -Recurse -File | Unblock-File
  $logPath = Join-Path $env:TEMP "Win11Debloat-$DebloatVersion.log"
  $argumentText = ($DebloatArguments + @('-LogPath', "'$logPath'")) -join ' '
  Invoke-Elevated -Description 'Win11Debloat' -ScriptBlock ([scriptblock]::Create(
      "& '$script' $argumentText"))
  Write-Note "Log: $logPath. Revert from Win11Debloat's GUI (Restore backup) or the restore point."
}

# --- 3. Apps and OS settings -----------------------------------------------------

Write-Step 'winget configure (apps and OS settings)'
$configuration = Join-Path $WindowsDir 'configuration.dsc.yaml'
Invoke-Native -FilePath 'winget' -ArgumentList @(
  'configure', '--file', $configuration,
  '--accept-configuration-agreements', '--disable-interactivity'
)
Update-SessionPath

# --- 4. Native dotfiles -----------------------------------------------------------

Write-Step 'Dotfiles (native Windows subset)'

$documents = [Environment]::GetFolderPath('MyDocuments')  # follows OneDrive redirection
$pwshProfile = Join-Path $documents 'PowerShell\Microsoft.PowerShell_profile.ps1'
Install-File -Source (Join-Path $WindowsDir 'profile.ps1') -Destination $pwshProfile

$userHome = $env:USERPROFILE
Install-File -Source (Join-Path $WindowsDir '.wslconfig') -Destination (Join-Path $userHome '.wslconfig')
Install-File -Source (Join-Path $RepoRoot '.gitconfig') -Destination (Join-Path $userHome '.gitconfig')
Install-File -Source (Join-Path $RepoRoot '.gitignore_global') -Destination (Join-Path $userHome '.gitignore_global')
foreach ($name in @('attributes', 'yarn-merge-driver.sh')) {
  Install-File -Source (Join-Path $RepoRoot ".config\git\$name") `
    -Destination (Join-Path $userHome ".config\git\$name")
}
# Windows-only git settings go in the XDG global file, which git reads
# alongside ~/.gitconfig. The shared .gitconfig stays byte-identical to the
# repo, and these keys override the Git for Windows system config.
Install-File -Source (Join-Path $WindowsDir 'windows.gitconfig') `
  -Destination (Join-Path $userHome '.config\git\config')

# Seed the mise config once, like install.sh: an existing file is the user's.
$miseConfig = Join-Path $userHome '.config\mise\config.toml'
if (Test-Path -LiteralPath $miseConfig) {
  Write-Note "keeping    $miseConfig"
} else {
  Install-File -Source (Join-Path $RepoRoot 'config\mise\config.toml') -Destination $miseConfig
}
Assert-Command mise
Invoke-Native -FilePath 'mise' -ArgumentList @('install')

# --- 5. PowerShell modules ----------------------------------------------------------

Write-Step 'PowerShell modules'
Assert-Command pwsh
Invoke-Native -FilePath 'pwsh' -ArgumentList @(
  '-NoProfile', '-Command',
  'if (-not (Get-Module -ListAvailable -Name PSFzf)) { Install-PSResource -Name PSFzf -Scope CurrentUser -TrustRepository -ErrorAction Stop }'
)

# --- 6. SSH agent -------------------------------------------------------------------

Write-Step "SSH agent: $SshAgent"
$agentService = Get-Service -Name 'ssh-agent' -ErrorAction Ignore
if ($null -eq $agentService) {
  throw 'The OpenSSH Authentication Agent service is missing. Add the "OpenSSH Client" optional feature, then re-run.'
}
if ($SshAgent -eq 'Bitwarden') {
  # Bitwarden serves the same named pipe, so the Windows service must be off.
  if ($agentService.StartType -ne 'Disabled' -or $agentService.Status -ne 'Stopped') {
    Invoke-Elevated -Description 'disable the OpenSSH Authentication Agent service' -ScriptBlock {
      Stop-Service -Name ssh-agent
      Set-Service -Name ssh-agent -StartupType Disabled
    }
  }
  Write-Note 'Enable it in Bitwarden: Settings > SSH agent. Keys live in the vault as "SSH key" items.'
} else {
  if ($agentService.StartType -ne 'Automatic' -or $agentService.Status -ne 'Running') {
    Invoke-Elevated -Description 'enable the OpenSSH Authentication Agent service' -ScriptBlock {
      Set-Service -Name ssh-agent -StartupType Automatic
      Start-Service -Name ssh-agent
    }
  }
  Write-Note 'Load a key with: ssh-add $env:USERPROFILE\.ssh\id_ed25519'
}

# --- 7. WSL -----------------------------------------------------------------------

if ($SkipWsl) {
  Write-Step 'WSL: skipped (-SkipWsl)'
} else {
  Write-Step "WSL: $WslDistro"
  # wsl.exe prints UTF-16 unless told otherwise.
  $env:WSL_UTF8 = '1'
  $distros = @(& wsl.exe --list --quiet 2>$null | ForEach-Object { $_.Trim() })
  $wslReady = $LASTEXITCODE -eq 0
  if ($wslReady -and ($distros -contains $WslDistro)) {
    Write-Note "$WslDistro is already installed."
  } else {
    $distroArgument = $WslDistro
    Invoke-Elevated -Description "wsl --install $distroArgument" -ScriptBlock ([scriptblock]::Create(
        "wsl.exe --install --distribution '$distroArgument' --no-launch; if (`$LASTEXITCODE -ne 0) { throw ""wsl --install exited `$LASTEXITCODE"" }"))
    Write-Note 'If this was the first WSL install, reboot before continuing.'
  }
}

# --- Done -----------------------------------------------------------------------------

Write-Step 'Done. Manual steps left (docs/windows.md has details):'
Write-Note '1. Reboot if WSL or Developer Mode was just enabled.'
Write-Note "2. Launch $WslDistro once to create the Linux user, then inside it:"
Write-Note '     git clone https://github.com/vinnymac/dotfiles ~/Sites/vinnymac/dotfiles'
Write-Note '     cd ~/Sites/vinnymac/dotfiles && ./install.sh'
Write-Note '3. Optional: create a Dev Drive for native Windows repos (Settings > System > Storage > Disks & volumes).'
Write-Note '4. Sign in: gh auth login, Bitwarden (unlock and enable the SSH agent), Tailscale.'
Write-Note '5. Windows Terminal: set PowerShell 7 as the default profile and JetBrainsMono Nerd Font as the font.'
