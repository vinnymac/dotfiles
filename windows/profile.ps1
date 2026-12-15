# PowerShell 7 profile: the native-Windows counterpart of ~/.shellrc + ~/.aliases.
#
# bootstrap.ps1 copies this to $PROFILE (CurrentUserCurrentHost). Load order
# follows ~/.shellrc:
#   1. environment (the ~/.exports equivalents)
#   2. interactive tooling: PSReadLine, fzf, Starship prompt, zoxide
#   3. mise, after every other PATH change so its tool versions win
#   4. aliases and functions (skipped in agent shells, like ~/.aliases)
#   5. ~/.extra.ps1, for machine-local settings and secrets (never committed)
#
# Every tool is optional: a missing one skips its block instead of erroring.
# Windows PowerShell 5.1 reads a different profile path, so 7.x syntax is fine.

#Requires -Version 7.4

# --- 1. Environment -----------------------------------------------------------
$env:GH_TELEMETRY = 'false'
$env:DO_NOT_TRACK = 'true'

function Test-Command([string]$Name) {
  [bool](Get-Command -Name $Name -CommandType Application, Function -ErrorAction Ignore)
}

# --- 2. Interactive tooling ---------------------------------------------------
# Emacs keys, to match `bindkey -e` in .zshrc and bash's readline default.
Set-PSReadLineOption -EditMode Emacs -HistoryNoDuplicates `
  -PredictionSource History -PredictionViewStyle ListView
Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward

if (Test-Command fd) {
  $env:FZF_DEFAULT_COMMAND = 'fd --hidden --strip-cwd-prefix --exclude .git'
  $env:FZF_CTRL_T_COMMAND = $env:FZF_DEFAULT_COMMAND
  $env:FZF_ALT_C_COMMAND = 'fd --type=d --hidden --strip-cwd-prefix --exclude .git'
}
# PSFzf gives Ctrl+T (files) and Ctrl+R (history), like `fzf --zsh`.
if ((Test-Command fzf) -and (Get-Module -ListAvailable -Name PSFzf)) {
  Import-Module PSFzf
  Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
}

# Starship replaces the prompt function, so it goes before zoxide and mise,
# which hook into it.
if (Test-Command starship) {
  Invoke-Expression (& starship init powershell)
}

if (Test-Command zoxide) {
  Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

# --- 3. mise ------------------------------------------------------------------
# Reads %USERPROFILE%\.config\mise\config.toml, the same file the Unix
# installer seeds from config/mise/config.toml.
if (Test-Command mise) {
  (& mise activate pwsh) | Out-String | Invoke-Expression
}

# --- 4. Aliases and functions -------------------------------------------------
# Agent shells (Claude Code, Cursor, Copilot) get stock commands, as in ~/.aliases.
$agentShell = "$env:CLAUDECODE$env:CURSOR_EDITOR$env:GITHUB_COPILOT_SHELL"
if (-not $agentShell) {

  # eza replaces ls. PowerShell ships `ls` as an alias for Get-ChildItem.
  if (Test-Command eza) {
    Remove-Alias -Name ls -Force -ErrorAction Ignore
    function ls  { eza --icons=always --all --tree --level=1 --group-directories-first @args }
    function lsd { eza --icons=always --all --tree --level=1 --only-dirs --group-directories-first @args }
    function ll  { eza --icons=always --all --grid --long --tree --level=1 --group-directories-first @args }
    function lld { eza --icons=always --all --grid --long --tree --level=1 --only-dirs --group-directories-first @args }
    # ~/.aliases adds --flags and --extended; neither means much on NTFS.
    function l   { eza --all --grid --header --long --tree --group-directories-first @args }
  }

  function Show-DirectoryListing {
    if (Test-Command eza) {
      eza --icons=always --all --grid --long --tree --level=1 --group-directories-first
    } else {
      Get-ChildItem -Force
    }
  }

  # cd: jump with zoxide when loaded, then list the new directory, as in
  # ~/.aliases. A failed jump throws before the listing.
  Remove-Alias -Name cd -Force -ErrorAction Ignore
  function cd {
    $ErrorActionPreference = 'Stop'
    if (Get-Command -Name __zoxide_z -CommandType Function -ErrorAction Ignore) {
      __zoxide_z @args
    } else {
      Set-Location @args
    }
    Show-DirectoryListing
  }

  function .. { cd .. }
  function ... { cd ../.. }
  function .... { cd ../../.. }

  function c { Clear-Host }
  function which { Get-Command -All @args }
  function unixtime { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

  function mcd([Parameter(Mandatory)][string]$Path) {
    New-Item -ItemType Directory -Path $Path -Force | Out-Null
    cd $Path
  }

  # pidport 3000: which process is listening on a TCP port.
  function pidport([Parameter(Mandatory)][int]$Port) {
    Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction Ignore |
      ForEach-Object { Get-Process -Id $_.OwningProcess }
  }

  if ((Test-Command fzf) -and (Test-Command bat)) {
    function preview { fzf --preview 'bat --color=always {}' @args }
  }

  # batf app.log: follow a file with syntax highlighting.
  if (Test-Command bat) {
    function batf([Parameter(Mandatory)][string]$Path) {
      if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "File '$Path' does not exist."
      }
      $language = [IO.Path]::GetExtension($Path).TrimStart('.')
      Get-Content -LiteralPath $Path -Tail 10 -Wait | bat -l $language --paging=never
    }
  }

  # Release-branch flow from ~/.aliases. Native commands throw on a non-zero
  # exit, so a failed checkout stops the sequence.
  function cfb([Parameter(Mandatory)][string]$Name) {
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    git checkout master
    git pull
    git checkout -b "release/feature/$Name"
    git push
    git checkout master
    git checkout -b $Name
  }

  function cpr([Parameter(Mandatory)][string]$Title) {
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    $branch = git rev-parse --abbrev-ref HEAD
    gh pr create --title $Title --base "release/feature/$branch" --fill --draft
  }

  function srpr {
    gh pr list --base master --label 'Type: Release'
  }

  function crpr([Parameter(Mandatory)][string]$Title) {
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    $branch = git rev-parse --abbrev-ref HEAD
    gh pr create --title $Title --base master --head "release/feature/$branch" --label 'Type: Release' --fill
  }
}
Remove-Variable agentShell

# --- 5. Machine-local settings --------------------------------------------------
$extra = Join-Path $HOME '.extra.ps1'
if (Test-Path -LiteralPath $extra) { . $extra }
Remove-Variable extra
