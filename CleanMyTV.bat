@echo off
rem ===========================================================================
rem  CleanMyTV - debloat an Android TV / Google TV set and replace its launcher
rem
rem  One-file installer + runner for https://github.com/Gathin23/cleanyourtv
rem  It downloads everything it needs (Python, JDK 17, Android SDK 34, the
rem  repo), asks for the TV's IP address and model, disables the bloat from
rem  that model's list, builds the CleanYourTV launcher and makes it Home.
rem
rem  Usage:  CleanMyTV.bat                      (interactive menu)
rem          CleanMyTV.bat full
rem          CleanMyTV.bat debloat
rem          CleanMyTV.bat launcher
rem          CleanMyTV.bat tune
rem          CleanMyTV.bat restore
rem          CleanMyTV.bat check
rem          CleanMyTV.bat tools
rem
rem  Both prompts can be skipped from the command line:
rem          CleanMyTV.bat full -TvHost 192.168.2.170 -Model sony-kd-55x85j
rem
rem  Extra switches:  -Update  -Reboot  -SkipConfig  -ForceSetupwraith
rem
rem  Nothing is uninstalled on the TV and nothing needs root. Everything is
rem  reversible with the "restore" option.
rem ===========================================================================
setlocal
title CleanMyTV

if /i "%~1"=="/?"   goto :usage
if /i "%~1"=="-h"   goto :usage
if /i "%~1"=="help" goto :usage

set "CYTV_RC=0"
set "CYTV_SELF=%~f0"
set "CYTV_PS1=%TEMP%\cleanmytv-%RANDOM%%RANDOM%.ps1"

where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo [X] Windows PowerShell was not found. This script needs it.
  goto :done
)

rem --- split the PowerShell payload out of the bottom of this file ----------
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$m='#@@'+'PAYLOAD@@'; $l=Get-Content -LiteralPath $env:CYTV_SELF; $s=$l | Select-String -SimpleMatch $m | Select-Object -First 1; if(-not $s){exit 3}; Set-Content -LiteralPath $env:CYTV_PS1 -Value ($l[$s.LineNumber..($l.Count-1)]) -Encoding UTF8"
if errorlevel 1 (
  echo [X] Could not unpack the script payload. Was this file edited?
  goto :done
)

if not exist "%CYTV_PS1%" (
  echo [X] Could not write the temporary script to %%TEMP%%.
  goto :done
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%CYTV_PS1%" %*
set "CYTV_RC=%ERRORLEVEL%"
del "%CYTV_PS1%" >nul 2>&1

echo.
if not "%CYTV_RC%"=="0" echo [i] Finished with exit code %CYTV_RC%.
goto :done

:usage
echo.
echo   CleanMyTV - clean up an Android TV / Google TV set
echo.
echo   CleanMyTV.bat             interactive menu
echo   CleanMyTV.bat full        debloat + launcher + screensaver
echo   CleanMyTV.bat debloat     only disable the bloat
echo   CleanMyTV.bat launcher    only build/install the launcher
echo   CleanMyTV.bat tune        apps button, pin apps to Home, change the look
echo   CleanMyTV.bat restore     undo everything
echo   CleanMyTV.bat check       re-apply after a firmware update
echo   CleanMyTV.bat tools       only install the prerequisites
echo.
echo   Skip the prompts:  CleanMyTV.bat full -TvHost 192.168.2.170 -Model sony-kd-55x85j
echo   Extra switches:    -Update  -Reboot  -SkipConfig  -ForceSetupwraith
echo.

:done
echo.
pause
endlocal & exit /b %CYTV_RC%

rem ===========================================================================
rem  Everything below the marker is the PowerShell half of this file.
rem  cmd.exe never reads it: the batch half always exits above.
rem ===========================================================================
#@@PAYLOAD@@
#requires -Version 5.1
<#
    CleanMyTV - PowerShell payload, unpacked and run by the .bat wrapper.
    A front end for https://github.com/Gathin23/cleanyourtv on Windows.
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('menu', 'full', 'debloat', 'launcher', 'restore', 'check', 'tune', 'tools')]
    [string]$Mode = 'menu',

    # IP address or hostname of the TV. Asked for when not given.
    [string]$TvHost = '',

    # Folder name under examples\ , e.g. sony-kd-55x85j. Asked for when not given.
    [string]$Model = '',

    # Re-pull the repo before running (discards local edits in the working copy).
    [switch]$Update,

    # Reboot the TV at the end and re-check that Home stayed put.
    [switch]$Reboot,

    # Leave launcher\app\src\main\res\values\config.xml exactly as shipped.
    [switch]$SkipConfig,

    # Only for a TV on wired Ethernet: disable the setup wizard even if it owns
    # the saved Wi-Fi network. On Wi-Fi this would take the TV off the network.
    [switch]$ForceSetupwraith
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }

# --------------------------------------------------------------------------- #
# Where everything lives                                                      #
# --------------------------------------------------------------------------- #
$Root   = Join-Path $env:LOCALAPPDATA 'CleanMyTV'
$DlDir  = Join-Path $Root 'downloads'
$JdkDir = Join-Path $Root 'jdk'
$SdkDir = Join-Path $Root 'android-sdk'
$Repo   = Join-Path $Root 'cleanyourtv'
$LogDir = Join-Path $Root 'logs'
$BakDir = Join-Path $Root 'backups'

foreach ($d in @($Root, $DlDir, $LogDir, $BakDir)) {
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

# --------------------------------------------------------------------------- #
# Constants                                                                   #
# --------------------------------------------------------------------------- #
$RepoGit  = 'https://github.com/Gathin23/cleanyourtv.git'
$RepoZip  = 'https://github.com/Gathin23/cleanyourtv/archive/refs/heads/main.zip'
$DefaultHost = '192.168.2.170'
$NewLauncher = 'com.gathin.tvhome'
$VewdBrowser = 'com.vewd.core.integration.dia'

# Apps worth a dock slot, best first. Only the ones actually on the TV are used.
$DockCandidates = @(
    'com.netflix.ninja',
    'com.google.android.youtube.tv',
    'com.amazon.amazonvideo.livingroom',
    'com.disney.disneyplus',
    'com.wbd.stream',
    'com.hulu.livingroomplus',
    'com.apple.atve.sony.appletv',
    'com.apple.atve.androidtv.appletv',
    'com.peacocktv.peacockandroid',
    'com.cbs.ca',
    'com.spotify.tv.android',
    'com.plexapp.android',
    'tv.twitch.android.app',
    'com.crunchyroll.crunchyroid',
    'com.google.android.youtube.tvmusic'
)

$JdkUrl    = 'https://aka.ms/download-jdk/microsoft-jdk-17-windows-x64.zip'
$PyUrl     = 'https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe'
$CltBuilds = @('15859902', '14742923', '13114758', '11076708')
$CltSha    = @{ '15859902' = '90ae805d20434428bffcb699c290860f19bb5f66a67e6b330067e3de801fb04a' }
$SdkPlatform   = 'platforms;android-34'
$SdkBuildTools = 'build-tools;34.0.0'

# Filled in as the run goes along.
$script:VenvPy        = $null
$script:JavaHome      = $null
$script:Examples      = $null
$script:Example       = $null     # the chosen examples\<model> entry
$script:ListPath      = $null
$script:StockLauncher = ''
$script:LiveTvPackage = ''
$script:HiddenApps    = @()
$script:DockApps      = @()
$script:TvInfo        = $null

# --------------------------------------------------------------------------- #
# Output helpers                                                              #
# --------------------------------------------------------------------------- #
function Write-Head([string]$t) {
    Write-Host ''
    Write-Host ('=' * 74) -ForegroundColor DarkCyan
    Write-Host "  $t" -ForegroundColor Cyan
    Write-Host ('=' * 74) -ForegroundColor DarkCyan
}
function Write-Step([string]$t) { Write-Host "`n--> $t" -ForegroundColor White }
function Write-Ok([string]$t)   { Write-Host "    [ok] $t" -ForegroundColor Green }
function Write-Info([string]$t) { Write-Host "    $t" -ForegroundColor Gray }
function Write-Note([string]$t) { Write-Host "    [!] $t" -ForegroundColor Yellow }
function Write-Bad([string]$t)  { Write-Host "    [X] $t" -ForegroundColor Red }

function Confirm-Go([string]$question, [string]$default = 'y') {
    $suffix = if ($default -eq 'y') { '[Y/n]' } else { '[y/N]' }
    while ($true) {
        $a = Read-Host "    $question $suffix"
        if (-not $a) { $a = $default }
        switch ($a.Trim().ToLower()) {
            'y' { return $true }
            'yes' { return $true }
            'n' { return $false }
            'no' { return $false }
        }
    }
}

# --------------------------------------------------------------------------- #
# Download / unzip                                                            #
# --------------------------------------------------------------------------- #
function Get-RemoteFile([string]$Url, [string]$Dest) {
    $ErrorActionPreference = 'Continue'   # curl writes its progress bar to stderr
    if (Test-Path -LiteralPath $Dest) {
        Write-Info ("already downloaded: " + (Split-Path -Leaf $Dest))
        return
    }
    Write-Info "downloading $Url"
    $tmp = "$Dest.part"
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        & $curl.Source -L --fail --retry 3 --retry-delay 2 --progress-bar -o $tmp $Url
        if ($LASTEXITCODE -ne 0) { throw "download failed: $Url" }
    }
    else {
        Invoke-WebRequest -Uri $Url -OutFile $tmp -UseBasicParsing -ErrorAction Stop
    }
    Move-Item -LiteralPath $tmp -Destination $Dest -Force -ErrorAction Stop
    if (-not (Test-Path -LiteralPath $Dest)) { throw "download failed: $Url" }
}

function Expand-Zip([string]$Zip, [string]$Dest) {
    $ErrorActionPreference = 'Continue'   # tar is chatty on stderr
    if (-not (Test-Path -LiteralPath $Dest)) { New-Item -ItemType Directory -Path $Dest -Force | Out-Null }
    $tar = Get-Command tar.exe -ErrorAction SilentlyContinue
    if ($tar) {
        & $tar.Source -xf $Zip -C $Dest | Out-Host
        if ($LASTEXITCODE -eq 0) { return }
        Write-Note 'tar could not read the archive; using Expand-Archive instead (slower)'
    }
    Expand-Archive -LiteralPath $Zip -DestinationPath $Dest -Force -ErrorAction Stop
}

# --------------------------------------------------------------------------- #
# Python                                                                      #
# --------------------------------------------------------------------------- #
function Resolve-Python {
    $ErrorActionPreference = 'Continue'
    $probe = "import sys;print('%d.%d' % sys.version_info[:2])"
    $py = Get-Command py.exe -ErrorAction SilentlyContinue
    if ($py) {
        $v = & $py.Source -3 -c $probe 2>$null
        if ($LASTEXITCODE -eq 0 -and "$v" -match '^3\.(9|1[0-9])') {
            $exe = & $py.Source -3 -c "import sys;print(sys.executable)" 2>$null
            if ($exe -and (Test-Path -LiteralPath "$exe")) { return "$exe".Trim() }
        }
    }
    foreach ($c in @(Get-Command python.exe -All -ErrorAction SilentlyContinue)) {
        if ($c.Source -like '*\WindowsApps\*') { continue }   # Store stub, not a real Python
        $v = & $c.Source -c $probe 2>$null
        if ($LASTEXITCODE -eq 0 -and "$v" -match '^3\.(9|1[0-9])') { return $c.Source }
    }
    foreach ($g in @(
            (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python3*\python.exe'),
            (Join-Path $env:ProgramFiles 'Python3*\python.exe'),
            'C:\Python3*\python.exe')) {
        $hit = Get-ChildItem -Path $g -ErrorAction SilentlyContinue |
               Sort-Object FullName -Descending | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

function Install-Python {
    $ErrorActionPreference = 'Continue'
    Write-Step 'Python 3'
    $p = Resolve-Python
    if ($p) { Write-Ok "using $p"; return $p }

    $wg = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($wg) {
        Write-Info 'installing Python 3.12 with winget'
        & $wg.Source install --id Python.Python.3.12 -e --source winget --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
        $p = Resolve-Python
        if ($p) { Write-Ok "installed: $p"; return $p }
    }

    Write-Info 'installing Python 3.12 from python.org (per-user, no admin needed)'
    $exe = Join-Path $DlDir 'python-3.12.10-amd64.exe'
    Get-RemoteFile $PyUrl $exe
    Start-Process -FilePath $exe -Wait -ArgumentList @(
        '/quiet', 'InstallAllUsers=0', 'PrependPath=1', 'Include_pip=1', 'Include_test=0'
    )
    Start-Sleep -Seconds 4
    $p = Resolve-Python
    if (-not $p) { throw 'Python 3 could not be installed automatically. Install it from python.org and run this again.' }
    Write-Ok "installed: $p"
    return $p
}

# --------------------------------------------------------------------------- #
# JDK 17 (private copy, nothing on the PATH is touched)                       #
# --------------------------------------------------------------------------- #
function Resolve-Jdk {
    if (-not (Test-Path -LiteralPath $JdkDir)) { return $null }
    $h = Get-ChildItem -LiteralPath $JdkDir -Directory -ErrorAction SilentlyContinue |
         Where-Object { Test-Path (Join-Path $_.FullName 'bin\java.exe') } |
         Select-Object -First 1
    if ($h) { return $h.FullName }
    if (Test-Path (Join-Path $JdkDir 'bin\java.exe')) { return $JdkDir }
    return $null
}

function Install-Jdk {
    Write-Step 'JDK 17 (Microsoft Build of OpenJDK)'
    $h = Resolve-Jdk
    if ($h) { Write-Ok "using $h"; return $h }
    $zip = Join-Path $DlDir 'microsoft-jdk-17-windows-x64.zip'
    Get-RemoteFile $JdkUrl $zip
    Write-Info 'unpacking the JDK'
    Expand-Zip $zip $JdkDir
    $h = Resolve-Jdk
    if (-not $h) { throw 'the JDK archive did not contain bin\java.exe' }
    Write-Ok "installed: $h"
    return $h
}

# --------------------------------------------------------------------------- #
# Android SDK: command-line tools + platform 34 + build-tools 34              #
# --------------------------------------------------------------------------- #
function Install-AndroidSdk([string]$JavaHome) {
    $ErrorActionPreference = 'Continue'
    Write-Step 'Android SDK (platform 34, build-tools 34.0.0)'
    $latest = Join-Path $SdkDir 'cmdline-tools\latest'
    $sdkmgr = Join-Path $latest 'bin\sdkmanager.bat'

    if (-not (Test-Path -LiteralPath $sdkmgr)) {
        $got = $false
        foreach ($b in $CltBuilds) {
            $name = "commandlinetools-win-${b}_latest.zip"
            $zip = Join-Path $DlDir $name
            try { Get-RemoteFile "https://dl.google.com/android/repository/$name" $zip }
            catch { Write-Note "build $b is no longer offered; trying an older one"; continue }

            if ($CltSha.ContainsKey($b)) {
                $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
                if ($hash -ne $CltSha[$b]) {
                    Write-Note 'the command-line tools checksum does not match the one published when this script was written (Google refreshes the build); continuing'
                }
                else { Write-Ok 'command-line tools checksum verified' }
            }

            $tmp = Join-Path $DlDir "clt-$b"
            if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
            Expand-Zip $zip $tmp
            $src = Join-Path $tmp 'cmdline-tools'
            if (-not (Test-Path -LiteralPath $src)) { continue }
            New-Item -ItemType Directory -Path (Split-Path -Parent $latest) -Force | Out-Null
            if (Test-Path -LiteralPath $latest) { Remove-Item -LiteralPath $latest -Recurse -Force }
            Move-Item -LiteralPath $src -Destination $latest -Force
            Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
            $got = $true
            break
        }
        if (-not $got) { throw 'could not download the Android command-line tools' }
        if (-not (Test-Path -LiteralPath $sdkmgr)) { throw "the command-line tools did not unpack to $latest" }
    }

    $env:JAVA_HOME        = $JavaHome
    $env:ANDROID_HOME     = $SdkDir
    $env:ANDROID_SDK_ROOT = $SdkDir

    $havePlatform = Test-Path (Join-Path $SdkDir 'platforms\android-34\android.jar')
    $haveTools    = Test-Path (Join-Path $SdkDir 'build-tools\34.0.0')
    if ($havePlatform -and $haveTools) {
        Write-Ok 'platform 34 and build-tools 34.0.0 are already installed'
        return
    }

    # Licences first: sdkmanager asks once per package and reads stdin.
    $yes = Join-Path $DlDir 'accept.txt'
    Set-Content -LiteralPath $yes -Value ((1..60 | ForEach-Object { 'y' }) -join "`r`n") -Encoding ASCII
    Write-Info 'accepting the Android SDK licences'
    & cmd.exe /c ('type "' + $yes + '" | "' + $sdkmgr + '" "--sdk_root=' + $SdkDir + '" --licenses') | Out-Null

    Write-Info 'installing platform 34, build-tools 34.0.0 and platform-tools (adb)'
    & cmd.exe /c ('"' + $sdkmgr + '" "--sdk_root=' + $SdkDir + '" "' + $SdkPlatform + '" "' + $SdkBuildTools + '" "platform-tools"')
    if ($LASTEXITCODE -ne 0) { throw "sdkmanager failed (exit code $LASTEXITCODE)" }
    Write-Ok "Android SDK ready at $SdkDir"
}

# --------------------------------------------------------------------------- #
# The repo                                                                    #
# --------------------------------------------------------------------------- #
function Get-Repo {
    $ErrorActionPreference = 'Continue'   # git reports its progress on stderr
    Write-Step 'CleanYourTV repository'
    $marker = Join-Path $Repo 'tools\tv.py'
    if (Test-Path -LiteralPath $marker) {
        if ($Update) {
            $git = Get-Command git.exe -ErrorAction SilentlyContinue
            if ($git -and (Test-Path (Join-Path $Repo '.git'))) {
                Write-Info 'updating the working copy (local edits are discarded)'
                & $git.Source -C $Repo checkout -- . 2>$null
                & $git.Source -C $Repo pull --ff-only
            }
            else {
                Write-Note 'this copy did not come from git; delete it to force a fresh download'
            }
        }
        Write-Ok "using $Repo"
        return
    }

    if (Test-Path -LiteralPath $Repo) { Remove-Item -LiteralPath $Repo -Recurse -Force }

    $git = Get-Command git.exe -ErrorAction SilentlyContinue
    if ($git) {
        Write-Info 'cloning with git'
        & $git.Source clone --depth 1 $RepoGit $Repo
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $marker)) { Write-Ok "cloned to $Repo"; return }
        Write-Note 'git clone did not work; downloading the zip instead'
        if (Test-Path -LiteralPath $Repo) { Remove-Item -LiteralPath $Repo -Recurse -Force }
    }

    $zip = Join-Path $DlDir 'cleanyourtv-main.zip'
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
    Get-RemoteFile $RepoZip $zip
    $tmp = Join-Path $DlDir 'repo-tmp'
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    Expand-Zip $zip $tmp
    $inner = Get-ChildItem -LiteralPath $tmp -Directory | Select-Object -First 1
    if (-not $inner) { throw 'the downloaded zip was empty' }
    Move-Item -LiteralPath $inner.FullName -Destination $Repo -Force
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path -LiteralPath $marker)) { throw 'the download did not contain the repository' }
    Write-Ok "downloaded to $Repo"
}

# --------------------------------------------------------------------------- #
# Python venv the repo's own tools expect at tools\venv                       #
# --------------------------------------------------------------------------- #
function New-ToolsVenv([string]$Python) {
    $ErrorActionPreference = 'Continue'   # pip warns on stderr
    Write-Step 'Python environment for the TV tools'
    $venv   = Join-Path $Repo 'tools\venv'
    $venvPy = Join-Path $venv 'Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $venvPy)) {
        & $Python -m venv $venv | Out-Host
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $venvPy)) { throw 'python -m venv failed' }
    }
    & $venvPy -c "import adb_shell, rsa, cryptography" 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Info 'installing adb-shell, rsa and cryptography'
        & $venvPy -m pip install --disable-pip-version-check --quiet --upgrade pip | Out-Host
        & $venvPy -m pip install --disable-pip-version-check -r (Join-Path $Repo 'tools\requirements.txt') | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'pip install of tools\requirements.txt failed' }
    }
    Write-Ok 'TV tools ready'
    return $venvPy
}

# --------------------------------------------------------------------------- #
# Talking to the TV                                                           #
# --------------------------------------------------------------------------- #
function Invoke-Tv {
    <#  Runs one or more shell lines on the TV through tools\tv.py --batch.
        Shell lines must be single-quoted in this script so PowerShell does not
        try to expand $(...) itself. #>
    param([Parameter(Mandatory = $true)][string[]]$Lines)

    $env:TV_HOST = $script:TvHost
    $tv = Join-Path $Repo 'tools\tv.py'
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $raw = ($Lines -join "`n") | & $script:VenvPy -I $tv --batch 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = $old

    $clean = @($raw | ForEach-Object { "$_" } | Where-Object { $_ -notmatch '^\$ ' })
    [pscustomobject]@{ Code = $code; Out = $clean; Raw = @($raw | ForEach-Object { "$_" }) }
}

function Get-TvValue([object]$result, [string]$key) {
    $re = '^\s*' + [regex]::Escape($key) + '=(.*)$'
    foreach ($l in $result.Out) {
        if ($l -match $re) { return $Matches[1].Trim() }
    }
    return ''
}

# --------------------------------------------------------------------------- #
# Prompt 1: the TV's address                                                  #
# --------------------------------------------------------------------------- #
function Read-TvHost {
    if ($script:TvHost) { Write-Ok "TV address: $($script:TvHost)"; return }
    Write-Step 'Which TV?'
    Write-Info 'The address is on the TV under Settings > Network & Internet, or in'
    Write-Info 'Settings > System > About > Status.'
    while ($true) {
        $a = (Read-Host "    IP address or hostname of the TV [$DefaultHost]").Trim()
        if (-not $a) { $a = $DefaultHost }
        if ($a -match '^[A-Za-z0-9][A-Za-z0-9._-]*$') { $script:TvHost = $a; break }
        Write-Note 'that does not look like an IP address or a hostname'
    }
    Write-Ok "TV address: $($script:TvHost)"
}

function Show-AdbHelp {
    Write-Host ''
    Write-Host '  Turn on network debugging on the TV first:' -ForegroundColor Yellow
    Write-Host '    1. Settings > System > About > Build  - press OK seven times'
    Write-Host '       ("You are now a developer")'
    Write-Host '    2. Settings > System > Developer options'
    Write-Host '         - USB debugging .......... ON'
    Write-Host '         - Network debugging ...... ON'
    Write-Host '           (older firmware calls it "ADB debugging" / "Wireless debugging")'
    Write-Host '    3. Leave the TV switched on, on its home screen.'
    Write-Host "    4. The first connection shows: Allow debugging from this computer?"
    Write-Host '       Pick "Always allow from this computer" with the remote.'
    Write-Host ''
}

function Test-TvConnection {
    Write-Step "Connecting to the TV at $($script:TvHost)"
    Show-AdbHelp
    $probe = @(
        'echo MODEL=$(getprop ro.product.model)',
        'echo DEVICE=$(getprop ro.build.device)',
        'echo BRAND=$(getprop ro.product.brand)',
        'echo NAME=$(getprop ro.product.name)',
        'echo SDK=$(getprop ro.build.version.sdk)',
        'echo BUILD=$(getprop ro.build.display.id)',
        'echo HOME=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -n 1)'
    )
    for ($try = 1; $try -le 5; $try++) {
        Write-Info "attempt $try of 5 ..."
        $r = Invoke-Tv $probe
        $model = Get-TvValue $r 'MODEL'
        if ($r.Code -eq 0 -and $model) {
            $info = [pscustomobject]@{
                Model  = $model
                Device = (Get-TvValue $r 'DEVICE')
                Brand  = (Get-TvValue $r 'BRAND')
                Name   = (Get-TvValue $r 'NAME')
                Sdk    = (Get-TvValue $r 'SDK')
                Build  = (Get-TvValue $r 'BUILD')
                Home   = (Get-TvValue $r 'HOME')
            }
            Write-Ok "connected: $($info.Brand) $($info.Model)"
            Write-Info "device $($info.Device), Android SDK $($info.Sdk)"
            Write-Info "build   $($info.Build)"
            Write-Info "home    $($info.Home)"
            $script:TvInfo = $info
            return $info
        }
        if ($r.Raw) { $r.Raw | Select-Object -Last 4 | ForEach-Object { Write-Info $_ } }
        if ($try -lt 5) {
            Write-Note 'no answer yet - check the "Allow debugging" prompt on the TV screen'
            Read-Host '    press Enter to try again (or Ctrl+C to stop)' | Out-Null
        }
    }
    throw "the TV at $($script:TvHost) did not answer. Check that it is switched on, on the same network, and that Network debugging is on."
}

# --------------------------------------------------------------------------- #
# Prompt 2: the TV model, i.e. which list under examples\                     #
# --------------------------------------------------------------------------- #
function Get-Examples {
    if ($script:Examples) { return $script:Examples }
    $dir = Join-Path $Repo 'examples'
    if (-not (Test-Path -LiteralPath $dir)) { throw "the repo has no examples folder at $dir" }
    Write-Info 'reading the bundled model lists ...'
    $out = New-Object System.Collections.ArrayList
    foreach ($d in (Get-ChildItem -LiteralPath $dir -Directory | Sort-Object Name)) {
        $list = Join-Path $d.FullName 'debloat.txt'
        if (-not (Test-Path -LiteralPath $list)) { continue }
        $desc = ''
        $meta = Join-Path $d.FullName 'tv.json'
        if (Test-Path -LiteralPath $meta) {
            try {
                $j = Get-Content -LiteralPath $meta -Raw | ConvertFrom-Json
                $desc = "$($j.tv)"
            }
            catch { $desc = '' }
        }
        if (-not $desc) {
            $first = @(Get-Content -LiteralPath $list -TotalCount 1)
            $desc = ("$first" -replace '^\s*#\s*', '')
        }
        [void]$out.Add([pscustomobject]@{
            Name = $d.Name; Dir = $d.FullName; List = $list; Desc = $desc
            NameKey = (Get-SearchKey $d.Name)
            Key     = (Get-SearchKey ($d.Name + ' ' + $desc))
        })
    }
    $script:Examples = @($out)
    Write-Ok "$($script:Examples.Count) model lists available"
    return $script:Examples
}

function Get-SearchKey([string]$s) {
    # "Sony KD-75X85J" and "sony kd 75x85j" both become "sonykd75x85j", so a
    # model typed the way it is printed on the TV matches a folder name.
    return ($s -replace '[^A-Za-z0-9]', '').ToLower()
}

function Find-ExampleSearch([string]$term) {
    <#  Four passes, loosest last. Returns the hits plus how they were found,
        so the caller can say when a match is not the model that was asked for. #>
    $all = Get-Examples
    $none = [pscustomobject]@{ Hits = @(); How = 'none'; Used = '' }
    $key = Get-SearchKey $term
    if (-not $key) { return $none }

    # 1. the whole thing, punctuation ignored: folder names first, then descriptions
    $hits = @($all | Where-Object { $_.NameKey.Contains($key) })
    if (-not $hits.Count) { $hits = @($all | Where-Object { $_.Key.Contains($key) }) }
    if ($hits.Count) { return [pscustomobject]@{ Hits = $hits; How = 'exact'; Used = $term } }

    $tokens = @(($term -replace '[^A-Za-z0-9]', ' ').ToLower() -split '\s+' | Where-Object { $_ })
    $ordered = @($tokens | Sort-Object -Property Length -Descending)

    # 2. every word somewhere in the entry
    if ($tokens.Count -gt 1) {
        $hits = @($all | Where-Object {
            $h = $_.Key
            $ok = $true
            foreach ($t in $tokens) { if (-not $h.Contains($t)) { $ok = $false; break } }
            $ok
        })
        if ($hits.Count) { return [pscustomobject]@{ Hits = $hits; How = 'all-words'; Used = $term } }
    }

    # 3. same series, other screen size: kd75x85j -> x85j
    foreach ($t in $ordered) {
        if ($t -cmatch '^(?:[a-z]{1,4})?[0-9]{2,3}([a-z][a-z0-9]{2,})$') {
            $series = $Matches[1]
            $hits = @($all | Where-Object { $_.Key.Contains($series) })
            if ($hits.Count) { return [pscustomobject]@{ Hits = $hits; How = 'series'; Used = $series } }
        }
    }

    # 4. the longest single word that matches anything (a brand, usually)
    foreach ($t in $ordered) {
        if ($t.Length -lt 3) { continue }
        $hits = @($all | Where-Object { $_.Key.Contains($t) })
        if ($hits.Count) { return [pscustomobject]@{ Hits = $hits; How = 'word'; Used = $t } }
    }
    return $none
}

function Get-ModelTokens([string]$s) {
    $t = ($s -replace '[^A-Za-z0-9]', ' ').ToLower()
    return @($t -split '\s+' | Where-Object { $_.Length -ge 2 })
}

function Find-ExampleMatches([object]$info) {
    if (-not $info) { return @() }
    $want = Get-ModelTokens (@($info.Brand, $info.Model, $info.Device, $info.Name) -join ' ')
    if (-not $want.Count) { return @() }
    $scored = foreach ($e in (Get-Examples)) {
        $have = Get-ModelTokens ($e.Name + ' ' + $e.Desc)
        $score = 0
        foreach ($w in $want) {
            if ($have -contains $w) { $score += 3 }
            elseif (@($have | Where-Object { $_.Contains($w) }).Count -gt 0) { $score += 1 }
        }
        [pscustomobject]@{ Example = $e; Score = $score }
    }
    @($scored | Where-Object { $_.Score -ge 3 } | Sort-Object -Property Score -Descending | Select-Object -First 6)
}

function Show-ExampleTable([object[]]$items) {
    for ($i = 0; $i -lt $items.Count; $i++) {
        $e = $items[$i]
        Write-Host ("    {0,3}  {1,-28} {2}" -f ($i + 1), $e.Name, $e.Desc)
    }
}

function Select-Example([object]$info) {
    Write-Step 'Which TV model?'

    if ($Model) {
        $hit = @(Get-Examples | Where-Object { $_.Name -eq $Model })
        if (-not $hit.Count) {
            $found = Find-ExampleSearch $Model
            $cand = @($found.Hits)
            if ($cand.Count -eq 1 -and $found.How -ne 'series') {
                $hit = $cand
                Write-Info "'$Model' resolved to $($cand[0].Name)"
            }
            else {
                if ($cand.Count) {
                    Write-Note "'$Model' does not name one list on its own. Candidates:"
                    Show-ExampleTable @($cand | Select-Object -First 12)
                    throw "pass -Model with one of the folder names above"
                }
                throw "nothing under examples\ matches '$Model'"
            }
        }
        $script:Example = $hit[0]
        Write-Ok "using the list you named: $($script:Example.Name)"
    }
    else {
        Write-Info 'The project ships a package list per TV model, under examples\.'
        Write-Info 'A list made for other firmware can disable things your set needs,'
        Write-Info 'so pick the one that matches this TV.'
        Write-Host ''
        Write-Info 'Type the model the way it is printed on the set - "Sony KD-75X85J",'
        Write-Info '"Sony KD75X85J", "KD75X85J" and "sony kd 75x85j" all work - or pick a'
        Write-Info 'number from the list below.'
        Write-Host ''
        $matched = Find-ExampleMatches $info
        if ($matched.Count) {
            Write-Info 'closest matches for what the TV reports:'
            Show-ExampleTable @($matched | ForEach-Object { $_.Example })
            Write-Host ''
        }
        else {
            Write-Note 'nothing matched what the TV reports automatically'
        }
        Write-Info 'or:  s = search by name or description     a = list every model'
        Write-Host ''

        $current = @($matched | ForEach-Object { $_.Example })
        while (-not $script:Example) {
            $a = (Read-Host '    number, search term, or s / a').Trim()
            if (-not $a) { continue }

            if ($a -match '^[0-9]+$' -and $current.Count) {
                $n = [int]$a
                if ($n -ge 1 -and $n -le $current.Count) { $script:Example = $current[$n - 1]; break }
                Write-Note "pick a number between 1 and $($current.Count)"
                continue
            }

            $term = $a
            if ($a -eq 'a') { $current = @(Get-Examples) }
            else {
                if ($a -eq 's') { $term = (Read-Host '    search for').Trim() }
                if (-not $term) { continue }
                $found = Find-ExampleSearch $term
                $current = @($found.Hits)
                Write-Host ''
                switch ($found.How) {
                    'all-words' { Write-Info "no list is named '$term'; these match every word in it:" }
                    'series' {
                        Write-Note "there is no list for '$term'."
                        Write-Note "These are the sets in the same series ('$($found.Used)'). A different"
                        Write-Note 'screen size usually runs the same firmware, but check the device line'
                        Write-Note 'shown after you pick one before you use it.'
                    }
                    'word' { Write-Info "no list is named '$term'; these match '$($found.Used)':" }
                }
            }

            if (-not $current.Count) { Write-Note "nothing under examples\ matches '$term'"; continue }
            if ($current.Count -eq 1) { $script:Example = $current[0]; break }
            if ($current.Count -gt 30) {
                Write-Note "$($current.Count) lists match - showing the first 30, narrow the search for the rest"
                $current = @($current | Select-Object -First 30)
            }
            Write-Host ''
            Show-ExampleTable $current
            Write-Host ''
        }
    }

    $script:ListPath = $script:Example.List
    Read-ListHeader
    Write-Host ''
    Write-Info "list:  examples\$($script:Example.Name)\debloat.txt"
    Write-Info "for:   $($script:Example.Desc)"
    $pkgs = Get-ListPackages
    Write-Info "holds: $($pkgs.Count) packages to disable"
    if ($script:StockLauncher) { Write-Info "stock launcher: $($script:StockLauncher)" }
    if ($script:LiveTvPackage) { Write-Info "live TV app:    $($script:LiveTvPackage)" }

    if ($info -and $info.Device) {
        $hay = ($script:Example.Name + ' ' + $script:Example.Desc + ' ' + (Get-Content -LiteralPath $script:ListPath -TotalCount 40 | Out-String)).ToLower()
        if ($hay.Contains($info.Device.ToLower())) {
            Write-Ok "this list names your TV's device ($($info.Device))"
        }
        else {
            Write-Note "this list does not mention your TV's device ($($info.Device)) - check that it is really for this set"
        }
    }

    if (-not $Model) {
        if (-not (Confirm-Go 'Use this list?' 'y')) { $script:Example = $null; return (Select-Example $info) }
    }
}

function Get-ListPackages {
    if (-not $script:ListPath) { return @() }
    return @(Get-Content -LiteralPath $script:ListPath |
             ForEach-Object { ($_ -replace '#.*$', '').Trim() } |
             Where-Object { $_ } |
             ForEach-Object { ($_ -split '\s+')[0] })
}

function Read-ListHeader {
    <#  The lists carry their own notes. Most name the stock launcher and the
        tuner app; some do not, so both stay optional. #>
    $script:StockLauncher = ''
    $script:LiveTvPackage = ''
    $pkgRe = '([A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z0-9_]+)+)'
    $head = @(Get-Content -LiteralPath $script:ListPath -TotalCount 60 | Where-Object { $_ -match '^\s*#' })

    foreach ($l in $head) {
        if ($l -match ('[Ss]tock launcher[^:]*:\s*' + $pkgRe)) { $script:StockLauncher = $Matches[1]; break }
    }
    if (-not $script:StockLauncher) {
        # "Undo: ... restore.sh examples/<model>/debloat.txt <stock launcher>"
        foreach ($l in $head) {
            if ($l -match ('restore\.(?:sh|ps1)\s+\S+\s+' + $pkgRe)) { $script:StockLauncher = $Matches[1]; break }
        }
    }
    if (-not $script:StockLauncher -and $script:TvInfo -and $script:TvInfo.Home) {
        # Fall back to whatever owns Home on the TV right now.
        $owner = ($script:TvInfo.Home -split '/')[0]
        if ($owner -and $owner -ne 'android' -and $owner -ne $NewLauncher -and $owner -match ('^' + $pkgRe + '$')) {
            $script:StockLauncher = $owner
            Write-Info "the list does not name a stock launcher; using the one that owns Home now ($owner)"
        }
    }

    foreach ($l in $head) {
        if ($l -match ('[Ll]ive TV[^:]*:\s*' + $pkgRe)) { $script:LiveTvPackage = $Matches[1]; break }
    }
}

# --------------------------------------------------------------------------- #
# Backup                                                                      #
# --------------------------------------------------------------------------- #
function Backup-TvState {
    Write-Step 'Backing up the current state of the TV'
    $dir = Join-Path $BakDir (Get-Date -Format 'yyyy-MM-dd_HHmmss')
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $jobs = [ordered]@{
        'packages-all.txt'      = 'pm list packages'
        'packages-disabled.txt' = 'pm list packages -d --user 0'
        'packages-enabled.txt'  = 'pm list packages -e --user 0'
        'home-activity.txt'     = 'cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME'
        'home-claimants.txt'    = 'cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.HOME'
        'settings-secure.txt'   = 'settings list secure'
        'settings-global.txt'   = 'settings list global'
        'settings-system.txt'   = 'settings list system'
        'getprop.txt'           = 'getprop'
    }
    foreach ($name in $jobs.Keys) {
        $r = Invoke-Tv @($jobs[$name])
        Set-Content -LiteralPath (Join-Path $dir $name) -Value $r.Out -Encoding UTF8
    }
    $note = @(
        "tv host : $($script:TvHost)",
        "model   : $(if ($script:TvInfo) { $script:TvInfo.Model } else { '' })",
        "device  : $(if ($script:TvInfo) { $script:TvInfo.Device } else { '' })",
        "build   : $(if ($script:TvInfo) { $script:TvInfo.Build } else { '' })",
        "list    : $($script:ListPath)",
        "stock   : $($script:StockLauncher)"
    )
    Set-Content -LiteralPath (Join-Path $dir 'run.txt') -Value $note -Encoding UTF8
    Write-Ok "backup written to $dir"
    return $dir
}

# --------------------------------------------------------------------------- #
# Launcher configuration for this TV                                          #
# --------------------------------------------------------------------------- #
function Get-DockApps {
    $r = Invoke-Tv @('pm list packages')
    $have = @($r.Out | ForEach-Object { if ("$_".Trim() -match '^package:(\S+)') { $Matches[1] } })
    if (-not $have.Count) { return @() }
    return @($DockCandidates | Where-Object { $have -contains $_ } | Select-Object -First 5)
}

function Get-HiddenApps {
    $hidden = New-Object System.Collections.ArrayList
    if ($script:LiveTvPackage) { [void]$hidden.Add($script:LiveTvPackage) }
    $r = Invoke-Tv @("pm list packages $VewdBrowser")
    if (@($r.Out | Where-Object { $_ -match [regex]::Escape($VewdBrowser) }).Count -gt 0) {
        [void]$hidden.Add($VewdBrowser)
    }
    return @($hidden)
}

function Set-LauncherConfig {
    Write-Step 'Tuning the launcher configuration for this TV'
    $cfg = Join-Path $Repo 'launcher\app\src\main\res\values\config.xml'
    if (-not (Test-Path -LiteralPath $cfg)) {
        Write-Note 'config.xml was not found; the launcher will be built with its defaults'
        return
    }

    # The pristine copy is kept OUTSIDE the res tree: Android's resource merger
    # refuses any file in res\values whose name does not end in .xml.
    $stray = "$cfg.original"
    $bak = Join-Path $Root 'config.xml.original'
    if (Test-Path -LiteralPath $stray) {
        if (Test-Path -LiteralPath $bak) { Remove-Item -LiteralPath $stray -Force }
        else { Move-Item -LiteralPath $stray -Destination $bak -Force }
    }
    if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $cfg -Destination $bak -Force }
    # Always build from the pristine copy, so a second run does not stack edits.
    Copy-Item -LiteralPath $bak -Destination $cfg -Force

    $script:DockApps   = Get-DockApps
    $script:HiddenApps = Get-HiddenApps

    $xml = New-Object System.Xml.XmlDocument
    $xml.PreserveWhitespace = $true
    $xml.Load($cfg)
    $res = $xml.SelectSingleNode('/resources')
    if (-not $res) { Write-Note 'config.xml has an unexpected shape; leaving it alone'; return }

    if ($script:LiveTvPackage) {
        $live = $res.SelectSingleNode("string[@name='live_tv_package']")
        if ($live) { $live.InnerText = $script:LiveTvPackage; Write-Info "live TV app .... $($script:LiveTvPackage)" }
    }
    else {
        Write-Info 'live TV app .... not named by this list, leaving the default'
    }

    foreach ($pair in @(
            @{ Name = 'hidden_apps'; Values = $script:HiddenApps },
            @{ Name = 'dock_apps';   Values = $script:DockApps })) {
        if (-not @($pair.Values).Count) { continue }
        $arr = $res.SelectSingleNode("string-array[@name='$($pair.Name)']")
        if (-not $arr) { continue }
        foreach ($old in @($arr.SelectNodes('item'))) { $arr.RemoveChild($old) | Out-Null }
        foreach ($p in $pair.Values) {
            $item = $xml.CreateElement('item')
            $item.InnerText = $p
            $arr.AppendChild($item) | Out-Null
        }
        Write-Info ("{0,-15} {1}" -f $pair.Name, ($pair.Values -join ', '))
    }

    $xml.Save($cfg)
    Write-Ok "config.xml updated (the shipped copy is kept at $bak)"
}

# --------------------------------------------------------------------------- #
# The operations                                                              #
# --------------------------------------------------------------------------- #
function Invoke-Debloat {
    Write-Step 'Disabling the bloat from this model list'
    $pkgs = Get-ListPackages
    if (-not $pkgs.Count) { throw "the list $($script:ListPath) has no package names in it" }
    Write-Info "$($pkgs.Count) packages on the list, all disabled (not uninstalled) and reversible"

    if ($ForceSetupwraith) {
        Write-Note 'FORCE_SETUPWRAITH is on: the setup wizard will be disabled even if it owns the saved Wi-Fi network. Only safe on wired Ethernet.'
        $env:FORCE_SETUPWRAITH = '1'
    }

    Push-Location $Repo
    try {
        & (Join-Path $Repo 'tools\disable.ps1') -TvHost $script:TvHost $script:ListPath
    }
    finally {
        Pop-Location
        Remove-Item Env:\FORCE_SETUPWRAITH -ErrorAction SilentlyContinue
    }
    Write-Ok 'the list has been applied'
}

function Install-Launcher {
    Write-Step 'Building the launcher and handing Home over to it'
    $env:JAVA_HOME        = $script:JavaHome
    $env:ANDROID_HOME     = $SdkDir
    $env:ANDROID_SDK_ROOT = $SdkDir
    $env:GRADLE_USER_HOME = Join-Path $Root 'gradle'
    $env:TV_HOST          = $script:TvHost
    $env:PATH             = (Join-Path $script:JavaHome 'bin') + ';' + $env:PATH

    Write-Info 'the first build downloads Gradle and can take several minutes'
    Push-Location $Repo
    try {
        & (Join-Path $Repo 'launcher\build-and-install.ps1') -TvHost $script:TvHost
    }
    catch {
        $msg = "$($_.Exception.Message)"
        if ($msg -match 'setupwraith') {
            Write-Host ''
            Write-Note 'The Google TV setup wizard is still claiming Home. Fix it like this:'
            Write-Info '  - on Wi-Fi: Settings > Network & Internet, forget the network and join it again,'
            Write-Info '    then run this script again (the wizard can then be disabled safely);'
            Write-Info '  - on wired Ethernet: run this script again with  -ForceSetupwraith'
        }
        throw
    }
    finally { Pop-Location }

    Write-Step 'Pointing the screensaver at the launcher clock'
    $r = Invoke-Tv @(
        'settings put secure screensaver_components com.gathin.tvhome/.ClockDream',
        'settings put secure screensaver_enabled 1'
    )
    if ($r.Code -eq 0) { Write-Ok 'the launcher clock is now the screensaver' }
    else { Write-Note 'could not set the screensaver; pick "Clock" in the TV screensaver settings' }

    try { Set-AppsButton }
    catch {
        Write-Note "the Apps button could not be turned on: $($_.Exception.Message)"
        Write-Note 'the launcher is installed and is Home; run this script again and choose 5 to retry'
    }
}

function Set-AppsButton {
    <#  Turns on the app library and its round Apps button in the top bar, so
        every installed app can be pinned to Home - including phone-style apps
        that have no TV launcher entry and so never get a tile of their own.
        Pushed as a theme: the launcher reads it as an overlay over the config
        it was built with, so no rebuild is needed. #>
    Write-Step 'Turning on the Apps button'
    $dir  = Join-Path $Root 'theme-custom'
    $file = Join-Path $dir 'config.json'
    if (Test-Path -LiteralPath $file) {
        Write-Info "re-applying the launcher settings you already chose ($file)"
    }
    else {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        $theme = [ordered]@{ app_library = $true; library_button = $true }
        Set-Content -LiteralPath $file -Value ($theme | ConvertTo-Json) -Encoding ASCII
        Write-Info 'app_library and library_button on; the rest of the look is left as built'
    }
    Push-Location $Repo
    try { & (Join-Path $Repo 'tools\theme.ps1') -TvHost $script:TvHost $dir }
    finally { Pop-Location }
    Write-Ok 'Apps button on'
    Write-Info 'On the TV: press Home, then the round Apps button in the top bar (or go'
    Write-Info 'down past the last row to the small pill). OK on an app that is not on'
    Write-Info 'Home pins it there; OK on one already pinned opens it. Hold OK for Open,'
    Write-Info 'Add to Home, Remove from Home and App info. Hold OK on a Home tile to'
    Write-Info 'move or remove it.'
}

function Set-LauncherLook {
    Write-Head 'Apps button, pinning and the look of Home'
    Write-Host '  Home only gives a tile to apps that ship a TV launcher entry, so a' -ForegroundColor Gray
    Write-Host '  phone-style app (a sideloaded Twitch APK, for instance) never appears' -ForegroundColor Gray
    Write-Host '  on it. The Apps button opens a library of everything installed, and' -ForegroundColor Gray
    Write-Host '  pins any of it to Home. Installing the launcher turns this on already;' -ForegroundColor Gray
    Write-Host '  this is where you change how it behaves.' -ForegroundColor Gray
    Write-Host ''
    Write-Host '   1  Apps button, OK pins an app to Home            (the default)'
    Write-Host '   2  Apps button with tick boxes: tick everything you want on Home'
    Write-Host '   3  Apps button, OK opens any app (hold OK to pin it)'
    Write-Host '   4  Reset: back to the built-in configuration, Apps button off'
    Write-Host ''
    $pick = ''
    while ($pick -notin @('1', '2', '3', '4')) { $pick = (Read-Host '   choose 1-4').Trim() }

    Push-Location $Repo
    try {
        if ($pick -eq '4') {
            & (Join-Path $Repo 'tools\theme.ps1') -TvHost $script:TvHost -Reset
            $file = Join-Path (Join-Path $Root 'theme-custom') 'config.json'
            if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
            Write-Ok 'the launcher is back on its built-in configuration'
            return
        }

        $wide = Confirm-Go 'Also use a wider, darker grid closer to the Google TV home (6 columns, no wallpaper)?' 'n'

        $theme = [ordered]@{}
        if ($wide) {
            $theme['columns'] = 6
            $theme['rows_below_dock'] = 1
            $theme['background_color'] = '#000000'
            $theme['wallpaper'] = $false
        }
        $theme['app_library'] = $true
        $theme['library_button'] = $true
        if ($pick -eq '2') { $theme['app_library_selection'] = $true }
        elseif ($pick -eq '3') { $theme['library_ok_opens'] = $true }

        $dir = Join-Path $Root 'theme-custom'
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        $json = $theme | ConvertTo-Json
        Set-Content -LiteralPath (Join-Path $dir 'config.json') -Value $json -Encoding ASCII
        Write-Info 'pushing this configuration (no rebuild needed):'
        $json -split "`n" | ForEach-Object { Write-Info $_ }

        & (Join-Path $Repo 'tools\theme.ps1') -TvHost $script:TvHost $dir
    }
    finally { Pop-Location }

    Write-Ok 'pushed - Home restarts on the TV'
    Write-Host ''
    Write-Info 'On the TV: press Home, then the round Apps button in the top bar (or go'
    Write-Info 'down past the last row to the small pill).'
    switch ($pick) {
        '1' { Write-Info 'OK on an app that is not on Home pins it; OK on a pinned app opens it.' }
        '2' { Write-Info 'OK ticks an app; ticked apps are the ones on Home.' }
        '3' { Write-Info 'OK opens any app; hold OK to pin it to Home or unpin it.' }
    }
    Write-Info 'Hold OK on a Home tile to move it or remove it. Pinned apps survive'
    Write-Info 'restarts and app updates.'
}

function Invoke-Restore {
    Write-Head 'Putting the TV back the way it was'
    Push-Location $Repo
    try {
        if ($script:StockLauncher) {
            Write-Info "restoring Home to $($script:StockLauncher)"
            & (Join-Path $Repo 'tools\restore.ps1') -TvHost $script:TvHost -Stock $script:StockLauncher $script:ListPath
        }
        else {
            Write-Note 'no stock launcher is known for this set; restore.ps1 will use its own default'
            & (Join-Path $Repo 'tools\restore.ps1') -TvHost $script:TvHost $script:ListPath
        }
    }
    finally { Pop-Location }

    # Put the original screensaver back if a backup of this TV has it.
    $bak = Get-ChildItem -LiteralPath $BakDir -Directory -ErrorAction SilentlyContinue |
           Sort-Object Name -Descending | Select-Object -First 1
    if ($bak) {
        $sec = Join-Path $bak.FullName 'settings-secure.txt'
        if (Test-Path -LiteralPath $sec) {
            $line = Select-String -LiteralPath $sec -Pattern '^screensaver_components=' | Select-Object -First 1
            if ($line) {
                $val = ($line.Line -split '=', 2)[1]
                if ($val -and $val -ne 'null') {
                    Invoke-Tv @("settings put secure screensaver_components $val") | Out-Null
                    Write-Ok "screensaver put back to $val"
                }
            }
        }
    }

    if (Confirm-Go 'Also remove the CleanYourTV launcher from the TV?' 'y') {
        $r = Invoke-Tv @("pm uninstall --user 0 $NewLauncher")
        if ($r.Out -match 'Success') { Write-Ok 'launcher removed' }
        else { Write-Note 'the TV did not confirm the uninstall; it is harmless to leave it installed' }
    }
    Write-Ok 'restore finished - press Home on the remote to check'
}

function Invoke-DriftCheck {
    $ErrorActionPreference = 'Continue'
    Write-Head 'Checking what a firmware update put back'
    Push-Location $Repo
    try {
        $env:TV_HOST = $script:TvHost
        & $script:VenvPy -I (Join-Path $Repo 'tools\check.py') --fix $script:ListPath $NewLauncher
        $code = $LASTEXITCODE
    }
    finally { Pop-Location }
    if ($code -eq 0) { Write-Ok 'the TV matches the list' }
    elseif ($code -eq 1) { Write-Note 'some packages could not be re-disabled; see the output above' }
    else { Write-Bad "check.py could not read the TV or the list (exit code $code)" }
}

# --------------------------------------------------------------------------- #
# Final report                                                                #
# --------------------------------------------------------------------------- #
function Show-Result {
    Write-Head 'Result'
    $wanted = Get-ListPackages
    $r = Invoke-Tv @(
        'echo HOME=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -n 1)',
        'pm list packages -d --user 0'
    )
    $homeOwner = Get-TvValue $r 'HOME'
    $off = @($r.Out | ForEach-Object { if ("$_".Trim() -match '^package:(\S+)') { $Matches[1] } })
    $hit = @($wanted | Where-Object { $off -contains $_ })

    if ($homeOwner -like "$NewLauncher/*") { Write-Ok "Home is the CleanYourTV launcher ($homeOwner)" }
    elseif ($homeOwner) { Write-Note "Home is $homeOwner" }
    else { Write-Note 'could not read which app owns Home' }

    if ($wanted.Count) { Write-Ok "$($hit.Count) of $($wanted.Count) listed packages are disabled" }
    Write-Info "$($off.Count) packages are disabled on the TV in total"
    Write-Info ''
    Write-Info "Backups, logs and the repo live in $Root"
    Write-Info 'To undo everything, run this file again and choose "restore".'
}

function Invoke-TvReboot {
    Write-Step 'Rebooting the TV'
    Invoke-Tv @('svc power reboot') | Out-Null
    Write-Info 'waiting 70 seconds for the TV to come back'
    Start-Sleep -Seconds 70
    for ($i = 1; $i -le 6; $i++) {
        $r = Invoke-Tv @('echo HOME=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -n 1)')
        $homeOwner = Get-TvValue $r 'HOME'
        if ($homeOwner) {
            if ($homeOwner -like "$NewLauncher/*") { Write-Ok "after the reboot Home is still $homeOwner" }
            else { Write-Note "after the reboot Home is $homeOwner" }
            return
        }
        Start-Sleep -Seconds 15
    }
    Write-Note 'the TV did not answer after the reboot; check it with the remote'
}

# --------------------------------------------------------------------------- #
# Session setup                                                               #
# --------------------------------------------------------------------------- #
function Initialize-Tools([switch]$NeedBuildTools) {
    Write-Head 'Tools and downloads'
    $python = Install-Python
    Get-Repo
    $script:VenvPy = New-ToolsVenv $python
    if ($NeedBuildTools) {
        $script:JavaHome = Install-Jdk
        Install-AndroidSdk $script:JavaHome
    }
}

function Initialize-Session([switch]$NeedBuildTools, [switch]$NeedModel) {
    Write-Head 'CleanMyTV'
    Read-TvHost
    Initialize-Tools -NeedBuildTools:$NeedBuildTools
    $info = Test-TvConnection
    if ($NeedModel) { Select-Example $info }
    return $info
}

# --------------------------------------------------------------------------- #
# Menu                                                                        #
# --------------------------------------------------------------------------- #
function Show-Menu {
    Write-Head 'CleanMyTV - clean up an Android TV / Google TV set'
    Write-Host '  Using github.com/Gathin23/cleanyourtv, over the network, no root:' -ForegroundColor Gray
    Write-Host '   - disables viewing trackers, vendor telemetry, promo and demo apps' -ForegroundColor Gray
    Write-Host '     from a package list written for your TV model' -ForegroundColor Gray
    Write-Host '   - builds a small home screen and makes it the launcher' -ForegroundColor Gray
    Write-Host '   - nothing is uninstalled, and every step can be undone' -ForegroundColor Gray
    Write-Host ''
    Write-Host '   1  Full clean: debloat, then launcher + screensaver   (recommended)'
    Write-Host '   2  Debloat only (keep the stock home screen)'
    Write-Host '   3  Launcher only (build, install, make it Home)'
    Write-Host '   4  Restore: put the TV back the way it was'
    Write-Host '   5  Apps button: pin any installed app to Home / change the look'
    Write-Host '   6  Check and re-apply after a firmware update'
    Write-Host '   7  Only download and install the tools'
    Write-Host '   8  Quit'
    Write-Host ''
    while ($true) {
        switch ((Read-Host '   choose 1-8')) {
            '1' { return 'full' }
            '2' { return 'debloat' }
            '3' { return 'launcher' }
            '4' { return 'restore' }
            '5' { return 'tune' }
            '6' { return 'check' }
            '7' { return 'tools' }
            '8' { return 'quit' }
        }
    }
}

# --------------------------------------------------------------------------- #
# Main                                                                        #
# --------------------------------------------------------------------------- #
$logFile = Join-Path $LogDir ('run-' + (Get-Date -Format 'yyyy-MM-dd_HHmmss') + '.log')
try { Start-Transcript -LiteralPath $logFile -Force | Out-Null; $transcript = $true }
catch { $transcript = $false }

$rc = 0
try {
    $action = $Mode
    if ($action -eq 'menu') { $action = Show-Menu }
    if ($action -eq 'quit') { return }

    switch ($action) {

        'tools' {
            Write-Head 'CleanMyTV'
            Initialize-Tools -NeedBuildTools
            Write-Head 'Done'
            Write-Ok "everything is installed under $Root"
            Write-Info "adb.exe (if you ever want it by hand): $SdkDir\platform-tools\adb.exe"
        }

        'debloat' {
            Initialize-Session -NeedModel | Out-Null
            Backup-TvState | Out-Null
            if (-not (Confirm-Go 'Disable the listed packages now?' 'y')) { return }
            Invoke-Debloat
            Show-Result
            if ($Reboot) { Invoke-TvReboot }
        }

        'launcher' {
            Initialize-Session -NeedBuildTools -NeedModel | Out-Null
            Backup-TvState | Out-Null
            if (-not $SkipConfig) { Set-LauncherConfig }
            Install-Launcher
            Show-Result
            if ($Reboot) { Invoke-TvReboot }
        }

        'full' {
            Initialize-Session -NeedBuildTools -NeedModel | Out-Null
            Backup-TvState | Out-Null
            Write-Host ''
            Write-Note 'The TV is about to change. Everything here is reversible with "restore".'
            if (-not (Confirm-Go 'Go ahead?' 'y')) { return }
            Invoke-Debloat
            if (-not $SkipConfig) { Set-LauncherConfig }
            Install-Launcher
            Show-Result
            if ($Reboot) { Invoke-TvReboot }
        }

        'restore' {
            Initialize-Session -NeedModel | Out-Null
            Invoke-Restore
        }

        'check' {
            Initialize-Session -NeedModel | Out-Null
            Invoke-DriftCheck
        }

        'tune' {
            Initialize-Session | Out-Null
            Set-LauncherLook
        }
    }
}
catch {
    Write-Host ''
    Write-Bad "$($_.Exception.Message)"
    if ($_.ScriptStackTrace) { Write-Host "    $($_.ScriptStackTrace)" -ForegroundColor DarkGray }
    Write-Host ''
    Write-Note 'Nothing further was changed on the TV.'
    Write-Note "The full log of this run is in $logFile"
    $rc = 1
}
finally {
    if ($transcript) { try { Stop-Transcript | Out-Null } catch { } }
}
exit $rc
