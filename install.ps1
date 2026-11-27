#Requires -Version 7.0
<#
.SYNOPSIS
    Windows Terminal 의 PowerShell 7 탭에 전자잉크(E-Ink) 테마를 입힌다.

.DESCRIPTION
    한 번 실행하면 아래를 모두 한다. 여러 번 실행해도 결과는 같다.
      1. 글꼴 설치  — fonts 폴더의 Courier Prime 을 사용자 글꼴로 설치. 한글 KoPub World 바탕이 없으면
                      한국출판인회의 누리집에서 받아 설치 (fonts 폴더에 직접 넣은 글꼴도 함께 설치)
      2. 터미널     — Windows Terminal 에 «E-Ink Paper» 색표를 넣고 PowerShell 프로필에 글꼴·셰이더·여백 적용
      3. 프로필     — PowerShell 프로필($PROFILE)에 입력 글자색·ls 폴더색 설정을 읽는 한 줄 추가
      4. git        — git lg 별칭의 «흰 글자»를 터미널 기본 글자색으로 (없으면 lg 별칭을 새로 만든다)
      5. Claude Code — 테마를 light-ansi 로
    바꾸는 설정 파일은 모두 같은 폴더에 «.eink-backup-날짜» 로 먼저 복사해 둔다.

.EXAMPLE
    pwsh -ExecutionPolicy Bypass -File .\install.ps1
#>
[CmdletBinding()]
param(
    # E-Ink 를 입힐 Windows Terminal 프로필. 기본값은 PowerShell 7 이 설치되면 터미널이 만드는 «PowerShell» 프로필
    [string]   $ProfileGuid = '{574e775e-4f2a-5b96-ac1e-a2962a402336}',
    # Windows Terminal settings.json 경로. 비우면 설치된 터미널(일반·Preview·압축판)을 모두 찾는다
    [string[]] $SettingsPath,
    [string]   $PowerShellProfile = $PROFILE.CurrentUserCurrentHost,
    [string]   $InstallDir = (Join-Path $env:LOCALAPPDATA 'eink-terminal'),
    [string]   $ClaudeSettings = (Join-Path $HOME '.claude\settings.json'),
    # 글꼴을 넣을 곳 (시험할 때만 바꾼다)
    [string]   $FontDir = (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'),
    [string]   $FontRegistryKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts',
    [switch]   $SkipFonts,
    # KoPub 글꼴을 한국출판인회의 누리집에서 자동으로 받지 않는다
    [switch]   $SkipKoPub,
    [switch]   $SkipGit,
    [switch]   $SkipClaude
)

$ErrorActionPreference = 'Stop'
$Repo   = $PSScriptRoot
$Stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$Marker = 'powershell7_digital_ink_theme'
$KoPubPage = 'https://www.kopus.org/biz-electronic-font2/'
$Warnings = [System.Collections.Generic.List[string]]::new()

function Write-Step([string] $Text) { Write-Host "`n▶ $Text" -ForegroundColor Cyan }
function Write-Done([string] $Text) { Write-Host "  ✓ $Text" }
function Write-Warn([string] $Text) { Write-Host "  ! $Text" -ForegroundColor Yellow; $Warnings.Add($Text) }

function Backup-File([string] $Path) {
    if (Test-Path -LiteralPath $Path) {
        $copy = "$Path.eink-backup-$Stamp"
        Copy-Item -LiteralPath $Path -Destination $copy
        Write-Done "백업: $copy"
    }
}

function Set-Property($Object, [string] $Name, $Value) {
    # 있는 값은 그 자리에서 바꾼다 — 지우고 다시 넣으면 설정 파일 안 순서가 흐트러진다
    if ($Object.PSObject.Properties[$Name]) { $Object.$Name = $Value }
    else { $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value }
}

$Theme = Get-Content -Raw (Join-Path $Repo 'theme\windows-terminal.json') | ConvertFrom-Json
$ShaderPath = Join-Path $InstallDir 'eink.hlsl'

# ── 1. 글꼴 ───────────────────────────────────────────────────────────────
if (-not $SkipFonts) {
    Write-Step '글꼴 설치'
    $fontDir = $FontDir
    $fontKey = $FontRegistryKey
    New-Item -ItemType Directory -Force -Path $fontDir | Out-Null
    if (-not (Test-Path $fontKey)) { New-Item -Path $fontKey -Force | Out-Null }

    $fontKeys = $fontKey, 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    function Get-FontEntry {
        foreach ($key in $fontKeys) {
            $item = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
            if ($item) { $item.PSObject.Properties | Where-Object { $_.Value -is [string] } }
        }
    }
    function Install-FontFile([System.IO.FileInfo] $Font) {
        # 이미 등록된 글꼴 파일 이름 (사용자·시스템 둘 다)
        if ((Get-FontEntry | ForEach-Object { Split-Path $_.Value -Leaf }) -contains $Font.Name) { Write-Done "이미 설치됨: $($Font.Name)"; return }
        $dest = Join-Path $fontDir $Font.Name
        Copy-Item -LiteralPath $Font.FullName -Destination $dest -Force
        $kind = if ($Font.Extension -eq '.otf') { 'OpenType' } else { 'TrueType' }
        New-ItemProperty -Path $fontKey -Name "$($Font.BaseName) ($kind)" -Value $dest -PropertyType String -Force | Out-Null
        Write-Done "설치: $($Font.Name)"
    }
    function Test-KoPub { [bool](Get-FontEntry | Where-Object { $_.Name -match 'KoPub' -and $_.Name -match 'Batang|바탕' }) }

    foreach ($font in Get-ChildItem (Join-Path $Repo 'fonts') -Include *.ttf, *.otf -File -Recurse) { Install-FontFile $font }

    # 한글 글꼴 KoPub World 바탕 — 저작권 때문에 저장소에 넣지 않았다. 없으면 한국출판인회의 누리집에서 직접 받아 설치한다
    if (-not $SkipKoPub -and -not (Test-KoPub)) {
        $temp = Join-Path ([IO.Path]::GetTempPath()) "eink-kopub-$Stamp"
        try {
            New-Item -ItemType Directory -Force -Path $temp | Out-Null
            $ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
            # 받는 주소는 해마다 바뀔 수 있어 누리집에서 찾고, 못 찾으면 2026년 주소를 쓴다
            $zipUrl = 'https://www.kopus.org/wp-content/uploads/2026/04/KOPUBWORLD_TTF_FONTS2026.zip'
            try {
                $page = Invoke-WebRequest -Uri $KoPubPage -UserAgent $ua -TimeoutSec 30
                $found = [regex]::Match($page.Content, 'https://[^"''\s]+KOPUBWORLD_TTF_FONTS\d*\.zip')
                if ($found.Success) { $zipUrl = $found.Value }
            } catch { }
            Write-Done "KoPub 글꼴 받는 중 (약 20MB): $zipUrl"
            $zip = Join-Path $temp 'kopub.zip'
            Invoke-WebRequest -Uri $zipUrl -UserAgent $ua -OutFile $zip -TimeoutSec 300
            Expand-Archive -LiteralPath $zip -DestinationPath $temp -Force
            # 바탕체만 쓴다 (돋움체는 쓰지 않는다)
            $batang = Get-ChildItem $temp -Recurse -File -Include *.ttf | Where-Object Name -match 'Batang'
            if (-not $batang) { throw '받은 파일에 바탕체 ttf 가 없습니다' }
            foreach ($font in $batang) { Install-FontFile $font }
        } catch {
            Write-Host "  ! KoPub 글꼴을 자동으로 받지 못했습니다: $($_.Exception.Message)" -ForegroundColor Yellow
        } finally {
            Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    if (-not (Test-KoPub)) {
        Write-Warn ("한글 글꼴 «KoPub World 바탕»이 없습니다. $KoPubPage 에서 «KoPub World 바탕체»를 받아 " +
            'fonts 폴더에 ttf 파일을 넣고 install.ps1 을 다시 실행하세요. 그 전까지 한글은 터미널 기본 글꼴로 보입니다.')
    }
}

# ── 2. Windows Terminal ───────────────────────────────────────────────────
Write-Step 'Windows Terminal 설정'
if (-not $SettingsPath) {
    $SettingsPath = @(
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"
        "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json"
    ) | Where-Object { Test-Path -LiteralPath $_ }
}
if (-not $SettingsPath) {
    Write-Warn 'Windows Terminal 설정 파일을 못 찾았습니다. 터미널을 한 번 열었다 닫은 뒤 다시 실행하세요.'
}

foreach ($path in $SettingsPath) {
    Write-Done "설정 파일: $path"
    $json = Get-Content -Raw -LiteralPath $path | ConvertFrom-Json   # 주석(//)이 있어도 읽힌다
    Backup-File $path

    # 색표: 같은 이름이 있으면 바꿔 끼운다
    $schemes = @($json.schemes | Where-Object { $_ -and $_.name -ne $Theme.scheme.name }) + $Theme.scheme
    Set-Property $json 'schemes' $schemes

    # 프로필 목록 (옛 형식은 profiles 가 곧 목록이다)
    if ($json.profiles -is [array]) {
        $list = $json.profiles
    } else {
        if (-not $json.profiles) { Set-Property $json 'profiles' ([pscustomobject]@{}) }
        if (-not $json.profiles.list) { Set-Property $json.profiles 'list' @() }
        $list = $json.profiles.list
    }

    $target = $list | Where-Object { $_.guid -eq $ProfileGuid } | Select-Object -First 1
    if (-not $target) {
        # 터미널이 아직 이 프로필을 settings.json 에 적지 않았다 — 같은 guid 로 덮어쓰기 항목을 만든다
        $target = [pscustomobject]@{ guid = $ProfileGuid; name = 'PowerShell'; source = 'Windows.Terminal.PowershellCore' }
        $list = @($list) + $target
        if ($json.profiles -is [array]) { Set-Property $json 'profiles' $list } else { Set-Property $json.profiles 'list' $list }
        Write-Done "프로필 항목을 새로 만들었습니다: $ProfileGuid"
    }

    foreach ($prop in $Theme.profile.PSObject.Properties) {
        if ($prop.Name -eq 'font') {
            if (-not $target.font) { Set-Property $target 'font' ([pscustomobject]@{}) }
            foreach ($f in $prop.Value.PSObject.Properties) { Set-Property $target.font $f.Name $f.Value }
        } elseif ($prop.Name -eq 'experimental.pixelShaderPath') {
            Set-Property $target $prop.Name $ShaderPath
        } else {
            Set-Property $target $prop.Name $prop.Value
        }
    }

    ConvertTo-Json -InputObject $json -Depth 64 | Set-Content -LiteralPath $path -Encoding utf8NoBOM
    Write-Done "«$($target.name)» 프로필에 E-Ink 적용"
}

# ── 셰이더와 프로필 스크립트를 설치 폴더로 ────────────────────────────────
Write-Step "테마 파일 복사: $InstallDir"
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Copy-Item -LiteralPath (Join-Path $Repo 'theme\eink.hlsl') -Destination $ShaderPath -Force
$profileScript = Join-Path $InstallDir 'eink-profile.ps1'
(Get-Content -Raw (Join-Path $Repo 'theme\eink-profile.ps1')).Replace('__EINK_PROFILE_GUID__', $ProfileGuid) |
    Set-Content -LiteralPath $profileScript -Encoding utf8BOM
Write-Done 'eink.hlsl · eink-profile.ps1'

# ── 3. PowerShell 프로필 ──────────────────────────────────────────────────
Write-Step "PowerShell 프로필: $PowerShellProfile"
$loadPath = if ($InstallDir -eq (Join-Path $env:LOCALAPPDATA 'eink-terminal')) { '$env:LOCALAPPDATA\eink-terminal\eink-profile.ps1' } else { $profileScript }
$loadLine = "if (Test-Path `"$loadPath`") { . `"$loadPath`" }  # E-Ink 테마 · $Marker"
try {
    $current = if (Test-Path -LiteralPath $PowerShellProfile) { Get-Content -Raw -LiteralPath $PowerShellProfile } else { '' }
    if ($current -and $current.Contains($Marker)) {
        Write-Done '이미 들어 있습니다'
    } else {
        New-Item -ItemType Directory -Force -Path (Split-Path $PowerShellProfile) | Out-Null
        Backup-File $PowerShellProfile
        # 맨 끝에 둔다 — oh-my-posh 같은 프롬프트 테마를 읽은 «뒤»에 색을 덮어써야 하므로
        $prefix = if ($current -and -not $current.EndsWith("`n")) { [Environment]::NewLine } else { '' }
        Add-Content -LiteralPath $PowerShellProfile -Value ($prefix + $loadLine) -Encoding utf8NoBOM
        Write-Done '맨 끝에 한 줄을 넣었습니다'
    }
} catch {
    # Windows 보안의 «제어된 폴더 액세스»가 켜져 있으면 문서 폴더 쓰기가 막힌다 — 우회하지 않고 사람에게 맡긴다
    Write-Warn "프로필에 쓰지 못했습니다($($_.Exception.Message)). 메모장으로 `$PROFILE 을 열어 맨 끝에 아래 줄을 직접 넣으세요:`n    $loadLine"
}

# ── 4. git lg ─────────────────────────────────────────────────────────────
if (-not $SkipGit) {
    Write-Step 'git lg 별칭'
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $defaultLg = "log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(default)%s%C(reset) %C(dim)- %an%C(reset)%C(bold yellow)%d%C(reset)' --all"
        foreach ($name in 'lg', 'lg1', 'lg2') {
            $value = git config --global --get "alias.$name"
            if ($value) {
                # 흰 글자는 흰 종이에서 안 보인다 — 기본 글자색은 밝은 탭·어두운 탭 모두에서 보인다
                $fixed = $value.Replace('%C(dim white)', '%C(dim)').Replace('%C(white)', '%C(default)')
                if ($fixed -ne $value) { git config --global "alias.$name" $fixed; Write-Done "$name 별칭의 흰 글자를 기본 글자색으로" }
                else { Write-Done "$name 별칭은 고칠 것이 없습니다" }
            } elseif ($name -eq 'lg') {
                git config --global alias.lg $defaultLg
                Write-Done 'lg 별칭을 새로 만들었습니다'
            }
        }
    } else {
        Write-Warn 'git 이 없어 건너뜁니다'
    }
}

# ── 5. Claude Code ────────────────────────────────────────────────────────
if (-not $SkipClaude) {
    Write-Step 'Claude Code 테마'
    if (Test-Path -LiteralPath $ClaudeSettings) {
        $text = Get-Content -Raw -LiteralPath $ClaudeSettings
        if ($text -match '"theme"\s*:\s*"light-ansi"') {
            Write-Done '이미 light-ansi 입니다'
        } else {
            # 파일 모양을 흐트러뜨리지 않게 글자만 바꾼다
            $new = if ($text -match '"theme"\s*:\s*"[^"]*"') { $text -replace '"theme"\s*:\s*"[^"]*"', '"theme": "light-ansi"' }
                   else { $text -replace '^\s*\{', "{`n  `"theme`": `"light-ansi`"," }
            try { $null = $new | ConvertFrom-Json } catch { $new = $null }
            if ($new) {
                Backup-File $ClaudeSettings
                Set-Content -LiteralPath $ClaudeSettings -Value $new -Encoding utf8NoBOM -NoNewline
                Write-Done 'light-ansi 로 바꿨습니다'
            } else {
                Write-Warn 'Claude Code 설정을 고치지 못했습니다. Claude Code 에서 /theme → «Light mode (ANSI colors only)» 를 고르세요.'
            }
        }
    } else {
        Write-Done 'Claude Code 설정이 아직 없습니다 — 설치 후 /theme 에서 «Light mode (ANSI colors only)» 를 고르세요'
    }
}

# ── 끝 ────────────────────────────────────────────────────────────────────
Write-Host "`n완료. Windows Terminal 창을 «모두» 닫고 다시 여세요 (새 글꼴은 터미널을 다시 켜야 보입니다)." -ForegroundColor Green
if ($Warnings.Count) {
    Write-Host "`n확인할 것 $($Warnings.Count)건:" -ForegroundColor Yellow
    $Warnings | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
}
exit 0   # git config --get 이 «별칭 없음»으로 남긴 종료 코드 1 을 끝 결과로 넘기지 않는다
