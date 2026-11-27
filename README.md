# PowerShell 7 전자잉크(E-Ink) 테마

Windows Terminal 의 PowerShell 7 탭을 전자잉크 화면처럼 만든다.
흰 종이 바탕 · 검은 글자 · 타자기 글꼴(Courier Prime) · 한글 바탕체(KoPub World 바탕) · 고정된 종이 입자(셰이더).

## 새 PC 에 적용하기

준비물: [Windows Terminal](https://aka.ms/terminal), [PowerShell 7](https://aka.ms/powershell) (git 은 선택)

```powershell
git clone https://github.com/doscode-kr/powershell7_digital_ink_theme.git
cd powershell7_digital_ink_theme
pwsh -ExecutionPolicy Bypass -File .\install.ps1
```

끝나면 **Windows Terminal 창을 모두 닫고 다시 연다.** 새 글꼴은 터미널을 다시 켜야 보인다.

> Windows Terminal 을 한 번도 안 열었으면 설정 파일이 없다. 한 번 열었다 닫은 뒤 실행한다.

### 한글 글꼴 (KoPub World 바탕)

KoPub 글꼴은 저작권 때문에 저장소에 넣지 않았다. 대신 `install.ps1` 이 설치돼 있지 않으면
[한국출판인회의 누리집](https://www.kopus.org/biz-electronic-font2/)에서 공식 글꼴 묶음(약 20MB)을 받아 바탕체만 설치한다.

자동으로 못 받았으면(인터넷이 막혔거나 누리집 주소가 바뀌었을 때) 위 누리집에서 «KoPub World 바탕체»를 직접 받아
`fonts` 폴더에 ttf 파일을 넣고 `install.ps1` 을 다시 실행한다. (`fonts` 폴더에 넣은 글꼴은 git 에 올라가지 않는다.)
사용 조건은 누리집의 라이선스 안내를 따른다.

## 무엇을 바꾸나

| 대상 | 바꾸는 것 |
|---|---|
| 글꼴 | Courier Prime(저장소에 포함)과 KoPub World 바탕(누리집에서 받음)을 사용자 글꼴로 설치 (관리자 권한 필요 없음) |
| Windows Terminal | «E-Ink Paper» 색표 추가 · PowerShell 프로필에 글꼴 13pt · 줄 간격 · 여백 · 회색조 글자 다듬기 · 종이 셰이더 |
| PowerShell 프로필 (`$PROFILE`) | 맨 끝에 한 줄 추가 — 입력 글자색을 기본 글자색으로, `ls` 폴더 이름을 파란 바탕 대신 굵은 글자로, oh-my-posh 2.x 프롬프트 글자색 보정 |
| git | `lg`·`lg1`·`lg2` 별칭의 흰 글자(`%C(white)`)를 기본 글자색으로. `lg` 가 없으면 새로 만든다 |
| Claude Code | 테마를 `light-ansi` 로 (`~/.claude/settings.json`) |

- 바꾸는 설정 파일은 모두 옆에 `*.eink-backup-날짜` 로 먼저 복사해 둔다.
- 여러 번 실행해도 결과는 같다.
- 셰이더와 프로필 스크립트는 `%LOCALAPPDATA%\eink-terminal` 에 복사하므로, 설치 뒤 이 폴더(클론)를 지워도 된다.
- E-Ink 는 PowerShell 탭에만 입힌다. 다른 탭(WSL 등)은 그대로다.

### 왜 이렇게 했나

E-Ink 색표는 모든 색을 검정으로 바꾼다. 그래서 «흰 글자»나 «색칠된 바탕»을 쓰는 프로그램은 글자가 사라진다.
- 흰 글자 → 흰 종이에서 안 보인다 → 기본 글자색(`ESC[39m`, git `%C(default)`)으로 바꿨다.
- 파란 바탕(`ls` 폴더) → 검은 바탕에 검은 글자 → 굵은 글자로 바꿨다.
- 청록 바탕(Claude Code 의 드래그 선택) → 청록만 회색(`#888888`)으로 남겼다.

## 옵션

```powershell
.\install.ps1 -SkipFonts      # 글꼴 설치 건너뛰기
.\install.ps1 -SkipKoPub      # KoPub 을 누리집에서 자동으로 받지 않기
.\install.ps1 -SkipGit        # git 별칭 건드리지 않기
.\install.ps1 -SkipClaude     # Claude Code 테마 건드리지 않기
.\install.ps1 -ProfileGuid '{...}'   # 다른 Windows Terminal 프로필에 입히기
```

E-Ink 탭 안에서는 환경변수 `EINK_TERMINAL=1` 이 켜진다. 상태줄 스크립트 같은 다른 프로그램이 이 값을 보고 흑백으로 그릴 수 있다.

## 막혔을 때

- **«프로필에 쓰지 못했습니다»** — Windows 보안의 «제어된 폴더 액세스»가 문서 폴더 쓰기를 막은 것이다. 스크립트가 알려 준 한 줄을 메모장으로 `$PROFILE` 맨 끝에 직접 넣는다.
- **«글꼴을 찾을 수 없습니다»** — 터미널이 설치 전부터 떠 있었다. 창을 모두 닫고 다시 연다.
- **`ls` 폴더가 여전히 검은 막대** — 새 탭을 연다. 프로필은 탭을 열 때 읽힌다.

## 되돌리기

```powershell
pwsh -ExecutionPolicy Bypass -File .\uninstall.ps1               # 터미널 설정·프로필 한 줄·설치 폴더 제거
pwsh -ExecutionPolicy Bypass -File .\uninstall.ps1 -RemoveFonts  # Courier Prime 글꼴까지 제거 (KoPub 은 남긴다)
```

git 별칭과 Claude Code 테마는 그대로 둔다 (어두운 탭에서도 잘 보이는 설정이다). Claude Code 테마는 `/theme` 에서 바꾼다.

## 라이선스

- Courier Prime — SIL Open Font License 1.1 ([`fonts/OFL-CourierPrime.txt`](fonts/OFL-CourierPrime.txt))
- KoPub World 글꼴 — 한국출판인회의 (저장소에 포함하지 않음 · 설치할 때 공식 누리집에서 받음)
