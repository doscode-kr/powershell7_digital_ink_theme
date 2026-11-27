#Requires -Version 7.0
<#
.SYNOPSIS
    install.ps1 이 입힌 E-Ink 테마를 걷어 낸다.

.DESCRIPTION
    - Windows Terminal: «E-Ink Paper» 색표와, 프로필에 넣은 글꼴·셰이더·여백 설정을 지운다 (터미널 기본값으로 돌아간다)
    - PowerShell 프로필: install.ps1 이 넣은 한 줄을 지운다
    - 설치 폴더(%LOCALAPPDATA%\eink-terminal)를 지운다
    글꼴, git lg 별칭, Claude Code 테마는 그대로 둔다. 글꼴까지 지우려면 -RemoveFonts 를 붙인다.

.EXAMPLE
    pwsh -ExecutionPolicy Bypass -File .\uninstall.ps1
#>
[CmdletBinding()]
param(
    [string]   $ProfileGuid = '{574e775e-4f2a-5b96-ac1e-a2962a402336}',
    [string[]] $SettingsPath,
    [string]   $PowerShellProfile = $PROFILE.CurrentUserCurrentHost,
    [string]   $InstallDir = (Join-Path $env:LOCALAPPDATA 'eink-terminal'),
    [switch]   $RemoveFonts
)

$ErrorActionPreference = 'Stop'
$Repo   = $PSScriptRoot
$Stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$Marker = 'powershell7_digital_ink_theme'
$Theme  = Get-Content -Raw (Join-Path $Repo 'theme\windows-terminal.json') | ConvertFrom-Json

function Write-Done([string] $Text) { Write-Host "  ✓ $Text" }

if (-not $SettingsPath) {
    $SettingsPath = @(
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"
        "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json"
    ) | Where-Object { Test-Path -LiteralPath $_ }
}

foreach ($path in $SettingsPath) {
    $json = Get-Content -Raw -LiteralPath $path | ConvertFrom-Json
    Copy-Item -LiteralPath $path -Destination "$path.eink-backup-$Stamp"

    if ($json.schemes) {
        $json.schemes = @($json.schemes | Where-Object { $_.name -ne $Theme.scheme.name })
    }
    $list = if ($json.profiles -is [array]) { $json.profiles } else { $json.profiles.list }
    $target = $list | Where-Object { $_.guid -eq $ProfileGuid } | Select-Object -First 1
    if ($target) {
        foreach ($prop in $Theme.profile.PSObject.Properties) {
            if ($prop.Name -eq 'font' -and $target.font) {
                foreach ($f in $prop.Value.PSObject.Properties) { $target.font.PSObject.Properties.Remove($f.Name) }
                if (-not @($target.font.PSObject.Properties).Count) { $target.PSObject.Properties.Remove('font') }
            } else {
                $target.PSObject.Properties.Remove($prop.Name)
            }
        }
    }
    ConvertTo-Json -InputObject $json -Depth 64 | Set-Content -LiteralPath $path -Encoding utf8NoBOM
    Write-Done "터미널 설정에서 걷어 냄: $path"
}

if (Test-Path -LiteralPath $PowerShellProfile) {
    $lines = Get-Content -LiteralPath $PowerShellProfile
    $kept  = $lines | Where-Object { -not $_.Contains($Marker) }
    if (@($kept).Count -ne @($lines).Count) {
        Copy-Item -LiteralPath $PowerShellProfile -Destination "$PowerShellProfile.eink-backup-$Stamp"
        Set-Content -LiteralPath $PowerShellProfile -Value $kept -Encoding utf8NoBOM
        Write-Done "프로필에서 한 줄 지움: $PowerShellProfile"
    }
}

if (Test-Path -LiteralPath $InstallDir) {
    Remove-Item -LiteralPath $InstallDir -Recurse -Force
    Write-Done "설치 폴더 지움: $InstallDir"
}

if ($RemoveFonts) {
    $fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $fontKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    foreach ($font in Get-ChildItem (Join-Path $Repo 'fonts') -Include *.ttf, *.otf -File -Recurse) {
        $item = Get-ItemProperty -Path $fontKey -ErrorAction SilentlyContinue
        $names = $item.PSObject.Properties | Where-Object { $_.Value -is [string] -and (Split-Path $_.Value -Leaf) -eq $font.Name } | ForEach-Object Name
        foreach ($n in $names) { Remove-ItemProperty -Path $fontKey -Name $n }
        $file = Join-Path $fontDir $font.Name
        if (Test-Path -LiteralPath $file) {
            try { Remove-Item -LiteralPath $file -Force; Write-Done "글꼴 지움: $($font.Name)" }
            catch { Write-Host "  ! $($font.Name) 은 사용 중이라 못 지웠습니다 — 다시 로그인한 뒤 지우세요" -ForegroundColor Yellow }
        }
    }
}

Write-Host "`n완료. Windows Terminal 창을 모두 닫고 다시 여세요." -ForegroundColor Green
