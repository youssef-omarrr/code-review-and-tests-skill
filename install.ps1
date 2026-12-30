<#
Installs the code-review-and-tests skill into a project (Windows PowerShell 5.1 or PowerShell 7+).

Usage: .\install.ps1 [project-path] [cursor|claude|both] [-Force]
  project-path  project root to install into (default: current directory)
  tool          cursor (default, also Grok Build) -> .cursor/, claude -> .claude/, both -> both
  -Force        overwrite agent files that already exist with the same name

Safe to run again. The installer does not edit .gitignore.
#>
[CmdletBinding()]
param(
  [Parameter(Position = 0)][string]$ProjectPath = "",
  [Parameter(Position = 1)][string]$Tool = "",
  [switch]$Force
)

$ErrorActionPreference = "Stop"
$SkillName = "code-review-and-tests"
$Src = $PSScriptRoot
$Tools = @("cursor", "claude", "both")

# "install.ps1 claude" means tool = claude, project = current directory
if ($Tools -contains $ProjectPath.ToLower() -and -not $Tool) { $Tool = $ProjectPath; $ProjectPath = "" }
if (-not $ProjectPath) { $ProjectPath = (Get-Location).Path }
if (-not $Tool) { $Tool = "cursor" }
$Tool = $Tool.ToLower()
if ($Tools -notcontains $Tool) { Write-Error "Unknown tool '$Tool'. Use cursor, claude or both."; exit 2 }

# ---------- checks ----------
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) { Write-Host "Node.js was not found. Install Node 18 or newer, then run this again." -ForegroundColor Red; exit 1 }
$nodeVersion = (& node -p "process.versions.node").Trim()
$nodeMajor = [int]($nodeVersion.Split(".")[0])
if ($nodeMajor -lt 18) { Write-Host "Node $nodeVersion is too old. This skill needs Node 18 or newer." -ForegroundColor Red; exit 1 }
if (-not (Test-Path -LiteralPath $ProjectPath -PathType Container)) { Write-Host "Project folder not found: $ProjectPath" -ForegroundColor Red; exit 1 }
$Project = (Resolve-Path -LiteralPath $ProjectPath).Path
foreach ($f in @("SKILL.md", "scripts\check-findings.mjs")) {
  if (-not (Test-Path -LiteralPath (Join-Path $Src $f))) { Write-Host "Missing $f next to this script. Run the installer from the full $SkillName folder." -ForegroundColor Red; exit 1 }
}

$script:Installed = New-Object System.Collections.Generic.List[string]
$script:Skipped = New-Object System.Collections.Generic.List[string]

function Rel([string]$p) {
  $r = $p
  if ($p.StartsWith($Project, [System.StringComparison]::OrdinalIgnoreCase)) { $r = $p.Substring($Project.Length).TrimStart("\", "/") }
  return $r.Replace("\", "/")
}
function EnsureDir([string]$d) { if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null } }

function CopyOne([string]$from, [string]$to, [switch]$Agent) {
  EnsureDir (Split-Path -Parent $to)
  if ($Agent -and (Test-Path -LiteralPath $to) -and -not $Force) {
    $same = (Get-FileHash -LiteralPath $from).Hash -eq (Get-FileHash -LiteralPath $to).Hash
    if ($same) { $script:Skipped.Add("$(Rel $to) (already up to date)") }
    else { $script:Skipped.Add("$(Rel $to) (exists and differs; use -Force to overwrite)") }
    return
  }
  Copy-Item -LiteralPath $from -Destination $to -Force
  $script:Installed.Add((Rel $to))
}

function CopyTree([string]$from, [string]$to) {
  EnsureDir $to
  Get-ChildItem -LiteralPath $from -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($from.Length).TrimStart("\", "/")
    $dest = Join-Path $to $rel
    EnsureDir (Split-Path -Parent $dest)
    Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
  }
  $script:Installed.Add("$(Rel $to)/")
}

function InstallInto([string]$toolDirName) {
  $d = Join-Path $Project $toolDirName
  $s = Join-Path $d "skills\$SkillName"
  EnsureDir $s
  Copy-Item -LiteralPath (Join-Path $Src "SKILL.md") -Destination (Join-Path $s "SKILL.md") -Force
  $script:Installed.Add("$toolDirName/skills/$SkillName/SKILL.md")
  CopyTree (Join-Path $Src "templates") (Join-Path $s "templates")
  CopyTree (Join-Path $Src "scripts") (Join-Path $s "scripts")
  Get-ChildItem -LiteralPath (Join-Path $Src "agents") -Filter *.md -File | ForEach-Object { CopyOne $_.FullName (Join-Path $d "agents\$($_.Name)") -Agent }
}

Write-Host "Installing $SkillName into $Project (tool: $Tool)"
switch ($Tool) {
  "cursor" { InstallInto ".cursor" }
  "claude" { InstallInto ".claude" }
  "both" { InstallInto ".cursor"; InstallInto ".claude" }
}

Write-Host ""
Write-Host "Installed / updated:"
$script:Installed | ForEach-Object { Write-Host "  + $_" }
if ($script:Skipped.Count -gt 0) { Write-Host "Skipped:"; $script:Skipped | ForEach-Object { Write-Host "  - $_" } }
Write-Host @"

Done. Next steps:
  1. Restart Cursor / Grok Build / Claude Code so it loads the new files.
  2. Ask: "Review this code and add tests"
  3. Answer what the feature should do when asked (or say you have no spec).
"@
