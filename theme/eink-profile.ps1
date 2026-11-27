# E-Ink 테마 — PowerShell 프로필에서 읽는 부분 (install.ps1 이 설치 폴더로 복사한다)
# __EINK_PROFILE_GUID__ 는 설치할 때 E-Ink 를 입힌 Windows Terminal 프로필의 guid 로 바뀐다.
$EinkProfileGuid = '__EINK_PROFILE_GUID__'

# 입력 글자를 «흰색» 대신 터미널 기본 글자색으로 칠한다 (어두운 탭에서도 그대로 보인다)
Set-PSReadLineOption -Colors @{
    Default                = "`e[39m"
    Command                = "`e[1;39m"
    Keyword                = "`e[1;39m"
    Parameter              = "`e[39m"
    Operator               = "`e[39m"
    Variable               = "`e[39m"
    String                 = "`e[39m"
    Number                 = "`e[39m"
    Member                 = "`e[39m"
    Type                   = "`e[39m"
    Comment                = "`e[90m"
    ContinuationPrompt     = "`e[39m"
    Emphasis               = "`e[4;39m"
    Error                  = "`e[4;39m"
    Selection              = "`e[7m"
    InlinePrediction       = "`e[90m"
    ListPrediction         = "`e[39m"
    ListPredictionSelected = "`e[7m"
}

if ($env:WT_PROFILE_ID -eq $EinkProfileGuid) {
    # 이 탭에서 뜨는 프로그램(상태줄 스크립트 등)이 E-Ink 탭인지 알 수 있게
    $env:EINK_TERMINAL = '1'

    # ls 의 폴더 이름을 «파란 바탕» 대신 굵은 글자로 (E-Ink 색표에서 파랑은 검정이라 글자가 묻힌다)
    $PSStyle.FileInfo.Directory = "`e[1m"

    # oh-my-posh 2.x(Agnoster 등) 프롬프트를 쓰면 — «흰 글자»를 검게, 검은 칸 위 글자는 희게
    if ($global:ThemeSettings) {
        $global:ThemeSettings.Colors.SessionInfoForegroundColor = [ConsoleColor]::Black
        $global:ThemeSettings.Colors.GitForegroundColor         = [ConsoleColor]::White
    }
}
