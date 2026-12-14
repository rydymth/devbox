<#
.SYNOPSIS
  devbox, locally: the Swift + Go terminal-Emacs container, run with podman on Windows.
  (In GitHub Codespaces you don't need this script: see README, "Codespaces".)

.DESCRIPTION
  The folder that holds this repo (its parent) is mounted at /workspaces, so every
  project next to devbox is at /workspaces/<name>: the same path a codespace uses.

.EXAMPLE
  .\devbox.ps1 up                       # create/start the container (builds the image the first time, ~15 min)
  .\devbox.ps1 pull                     # or: use the image GitHub Actions published, instead of building
  .\devbox.ps1 emacs deployer-swift     # Emacs at a project (path relative to the mounted folder)
  .\devbox.ps1 shell                    # bash inside it (then: e . / tmux / swift ... / go ...)
  .\devbox.ps1 stop                     # stop it (everything is kept)
  .\devbox.ps1 rebuild                  # new image + new container; volumes (caches, history, sign-ins) kept
  .\devbox.ps1 reset                    # remove container AND volumes (completely fresh)
#>
param(
    [ValidateSet("up", "shell", "emacs", "build", "pull", "stop", "rebuild", "reset", "status")][string]$Command = "up",
    [string]$Path = "."
)
$ErrorActionPreference = "Stop"
# podman answers "does it exist?" with exit codes; don't let a non-zero exit throw (PS 7.3+).
$PSNativeCommandUseErrorActionPreference = $false

$Name = "devbox"
$Image = "localhost/devbox:latest"
$Published = "ghcr.io/rydymth/devbox:latest"                   # what .github/workflows/image.yml pushes
$DevDir = $PSScriptRoot                                        # ...\devbox
$Root = (Resolve-Path (Join-Path $DevDir "..")).Path           # the folder holding devbox and your projects
$Work = "/workspaces"

# Swift projects whose .build folder lives in a volume instead of on the Windows mount
# (SwiftPM writes thousands of files and symlinks: slow and fragile there). Add a name here
# for each Swift project you build in the devbox, then run `rebuild`.
$SwiftProjects = @("deployer-swift")

$Volumes = @("devbox-emacs", "devbox-go", "devbox-swiftpm", "devbox-copilot", "devbox-copilot-cli") +
    ($SwiftProjects | ForEach-Object { "devbox-build-$_" })

# -it only when there is a console (scripts/CI have none). Truecolor for Emacs' theme.
$Tty = @(if ([Console]::IsInputRedirected) { "-i" } else { "-i"; "-t" })
$TermEnv = @("-e", "TERM=xterm-256color", "-e", "COLORTERM=truecolor")

function Get-ContainerState {
    $running = podman container inspect -f "{{.State.Running}}" $Name 2>$null
    if ($LASTEXITCODE -ne 0) { return "missing" }
    if ($running -eq "true") { "running" } else { "stopped" }
}
function Build-Image {
    Write-Host "Building $Image (first time takes a while: Swift toolchain, Emacs packages)..." -ForegroundColor Cyan
    podman build -t $Image -f (Join-Path $DevDir "Containerfile") $DevDir
    if ($LASTEXITCODE -ne 0) { throw "image build failed" }
}
function Get-PublishedImage {
    Write-Host "Pulling $Published (if the package is private: podman login ghcr.io first)..." -ForegroundColor Cyan
    podman pull $Published
    if ($LASTEXITCODE -ne 0) { throw "pull failed" }
    podman tag $Published $Image
}
function New-Container {
    podman image exists $Image; if ($LASTEXITCODE -ne 0) { Build-Image }

    $mounts = @(
        "-v", "${Root}:$Work",
        "-v", "$(Join-Path $DevDir 'emacs'):/opt/devbox/emacs",   # Emacs config, edited in the repo
        "-v", "devbox-emacs:/root/.emacs.d",                        # history, recent files, places
        "-v", "devbox-go:/root/go",                                 # Go module + build cache
        "-v", "devbox-swiftpm:/root/.cache/org.swift.swiftpm",      # SwiftPM's package cache
        "-v", "devbox-copilot:/root/.config/github-copilot",        # Copilot sign-in (Emacs)
        "-v", "devbox-copilot-cli:/root/.copilot"                   # Copilot CLI sign-in + history
    )
    foreach ($p in $SwiftProjects) { $mounts += @("-v", "devbox-build-${p}:$Work/$p/.build") }
    $gitconfig = Join-Path $env:USERPROFILE ".gitconfig"
    if (Test-Path $gitconfig) { $mounts += @("-v", "${gitconfig}:/run/devbox/gitconfig:ro") }
    $ssh = Join-Path $env:USERPROFILE ".ssh"
    if (Test-Path $ssh) { $mounts += @("-v", "${ssh}:/run/devbox/ssh:ro") }

    # git: the Windows mount shows every file as 0755 and repos may have core.filemode=true;
    # env-level config overrides the repo's. autocrlf=true matches Git for Windows.
    $gitEnv = @("-e", "GIT_CONFIG_COUNT=2",
        "-e", "GIT_CONFIG_KEY_0=core.fileMode", "-e", "GIT_CONFIG_VALUE_0=false",
        "-e", "GIT_CONFIG_KEY_1=core.autocrlf", "-e", "GIT_CONFIG_VALUE_1=true")
    # No ports are published: the deployer is a CLI. To reach a server you run in here from
    # Windows, add e.g. "-p", "8080:8080" and `rebuild` (pick a port Windows isn't using).
    $ports = @()

    # --init: a real PID 1 that reaps the Emacs server's finished child processes.
    podman run -d --init --name $Name --hostname $Name -w $Work @ports @gitEnv @mounts $Image
    if ($LASTEXITCODE -ne 0) { throw "podman run failed" }
    podman exec @Tty $Name bash /opt/devbox/post-create.sh
}
function Start-Dev {
    switch (Get-ContainerState) {
        "running" { }
        "stopped" { podman start $Name | Out-Null; if ($LASTEXITCODE -ne 0) { throw "podman start failed" } }
        "missing" { New-Container }
    }
}

switch ($Command) {
    "up"      { Start-Dev; Write-Host "Container '$Name' is up. Next: .\devbox.ps1 emacs <project>" -ForegroundColor Green }
    "shell"   { Start-Dev; podman exec @Tty @TermEnv -w $Work $Name bash -l }
    "emacs"   {
        Start-Dev
        # The path is relative to the mounted folder; forward slashes work from PowerShell too.
        $target = ($Path -replace '\\', '/')
        podman exec @Tty @TermEnv -w $Work $Name bash -lc "emacsclient -t -a '' '$target'"
    }
    "build"   { Build-Image }
    "pull"    {
        Get-PublishedImage
        if ((Get-ContainerState) -ne "missing") {
            Write-Host "The container still runs the old image: .\devbox.ps1 rebuild would rebuild locally;" -ForegroundColor Yellow
            Write-Host "to switch to the pulled one, remove it (podman rm -f $Name) and run up." -ForegroundColor Yellow
        }
    }
    "stop"    { if ((Get-ContainerState) -eq "running") { podman stop $Name | Out-Null }; Write-Host "stopped" }
    "rebuild" { if ((Get-ContainerState) -ne "missing") { podman rm -f $Name | Out-Null }; Build-Image; New-Container }
    "reset"   {
        if ((Get-ContainerState) -ne "missing") { podman rm -f $Name | Out-Null }
        podman volume rm -f @Volumes | Out-Null
        Write-Host "Container and volumes removed. Run .\devbox.ps1 up to start fresh." }
    "status"  { podman ps -a --filter "name=$Name"; podman volume ls --filter "name=devbox" }
}
