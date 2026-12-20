# PROJECT MAP — 구조 · 크기 · 공용 유틸 추적

> 이 문서는 저장소의 **구조·크기·공용 유틸을 추적하는 단일 문서**다.
> 소스 파일을 추가·삭제·분할했거나 **헬퍼를 공용으로 승격했으면 같은 작업에서 이 문서를 갱신한다.**
> 규칙 정의는 `DEVELOPMENT_GUIDE.md`의 「구조 리팩터링 기준(1,000줄 트리거)」과
> 「공용 유틸 승격 기준」 절을 정본으로 한다.
>
> **새 헬퍼를 만들기 전에 「공용 유틸 인벤토리」를 먼저 확인한다.**

## 구조 — VirtualBox 오프라인 디스크 탐색

구현된 파일과 예정 경로를 함께 추적한다. 새 파일을 추가하는 같은 작업에서 줄 수와 책임을
실측해 이 문서의 현재 파일 목록으로 승격한다.

| 경로 | 책임 | 관련 작업 ID |
| --- | --- | --- |
| `app/src/virtual_disk/mod.rs` | **구현됨** — `GuestFileSource`·파일 항목·오류 타입·백엔드 경계 | VDE-003 |
| `app/src/virtual_disk/vdi.rs` | **구현됨** — VDI 1.1 read-only 블록 리더와 잠금·VM 사용·원본 안정성 가드 | VDE-004~005 |
| `app/src/virtual_disk/partition.rs` | **구현됨** — MBR·EBR·protective MBR·GPT 검색과 CRC·범위 검증, MSR·BitLocker 파티션 상태 식별 | VDE-006·022 |
| `app/src/virtual_disk/ntfs.rs` | **구현됨** — NTFS 디렉터리 열거·기본 데이터 스트림 읽기·속성 보존·항목별 오류 경계 | VDE-007~008 |
| `app/src/virtual_disk/path_policy.rs` | **구현됨** — 게스트 경로의 호스트 매핑, 예약 이름·길이·링크 추적 안전 정책 | VDE-009 |
| `app/src/virtual_disk/copy.rs` | **구현됨** — 선택 파일·폴더의 청크 복사와 건너뜀·덮어쓰기·새 이름 충돌 정책, 메타데이터 결과 집계, 청크 단위 중지와 부분 파일 정리 | VDE-010~011·015 |
| `app/src/virtual_disk/copy/tests.rs` | **구현됨** — 복사 엔진의 충돌·청크·중지·실패·부분 결과 정리 회귀 테스트 | VDE-010~012·015 |
| `app/src/virtual_disk/issues.rs` | **구현됨** — 원본 변경·대상 쓰기·지원 불가·메타데이터 오류 분류, 부분 복사 결과와 항목별 억제 키 | VDE-012 |
| `app/src/virtual_disk/metadata.rs` | **구현됨** — 호스트 파일 속성·타임스탬프 적용과 구조화된 적용 실패 결과 | VDE-011 |
| `app/src/window/virtual_disk.rs` | **구현됨** — VDI 파일/파티션 설정 단계·연결 요약·디스크 변경/탐색 복귀·full-height 작업 화면 조합 | VDE-013·017·023·026 |
| `app/src/window/virtual_disk/explorer.rs` | **구현됨** — 폴더 트리·파일 목록의 가용 높이 배분·행 선택·경로 이동·단축키·접이식 열 너비 조절 | VDE-014·016·024~026 |
| `app/src/window/virtual_disk/copy.rs` | **구현됨** — 하단 copy footer·진행/결과 요약·접이식 보조 결과 오버레이·오류 억제 UI | VDE-012·015·026 |
| `app/src/app/virtual_disk_ops.rs` | **구현됨** — read-only VDI 열기·네이티브 VDI 파일 선택·파티션 연결·게스트 탐색/다중 선택·안전 오류 안내·설정/상세 표시의 일시적 상태 | VDE-013~014·016~017·023·026 |
| `app/src/app/tests/virtual_disk_workspace.rs` | full-height 공간 배분·설정 단계 왕복·오류/결과 상세 접근·복사 중 안전 조작 수용 테스트 | VDE-026 |
| `app/src/app/virtual_disk_copy.rs` | **구현됨** — 대상 폴더 입력/선택, read-only VDI 재연결 백그라운드 복사, 진행·중지·완료 요약 이벤트, 탐색기 keymap 등록 | VDE-015~016; 실제 이미지 E2E는 VDE-019 |
| `docs/VIRTUAL_DISK_BACKENDS.md` | **결정 정본** — 오프라인 VDI만 지원하고 실행 중 VM 파일 접근은 하지 않는다는 결정; Guest Control은 미채택 검토 이력 | VDE-021 |
| `scripts/Test-VdiSafetyE2E.ps1` | 테스트 전용 격리 앱 시작·조회 호출/원본 불변 단언·PID 식별 종료. UI 판정은 별도 실제 화면 증거로 수행 | VDE-017·023 |
| `scripts/testdata/vboxmanage-safety-probe.rs` | 실제 VM에 접근하지 않는 VBoxManage 프로세스 대역. 실행 중 응답·조회 실패·명령 trace를 제공 | VDE-017 |

안전 경계: 원본 VDI는 read-only로만 열고, 실행 중 VM의 VDI 직접 읽기는 구현하지 않는다.
실행 중 VM의 파일 접근은 직접 VDI 읽기와 Guest Control 모두 지원하지 않는다(VDE-021 종료).

2026-09-30 O-5 검증 도구 추가: `Test-VdiSafetyE2E.ps1` 147줄,
`vboxmanage-safety-probe.rs` 37줄. 제품 `app/src` 구조·줄 수는 변경하지 않았다.

## 구조 — OpenSSL enc 호환 암복호화

`SSL-001`의 코덱·설정·일시적 작업 상태·화면·테스트는 아래 파일 목록의 전용 모듈이
각각 소유한다. Windows/비Windows 공통 `NAV_TOOLS`에 `ActivePanel::OpenSsl`을 등록하고,
검증 초기 패널 `OpenSsl`은 `app/validation.rs`에서 해석한다. 플랫폼 공통 코드 경로라는
뜻이며 모든 OS의 실제 실행 검증을 뜻하지 않는다.

```mermaid
flowchart LR
    nav["app/state.rs · app/mod.rs<br/>공통 사이드바 · 패널 선택"] --> panel["window/openssl.rs<br/>입력 · 옵션 · 변환 · 결과"]
    panel --> ops["app/openssl_ops.rs<br/>일시적 위젯 · 구독 · 변환 조작"]
    ops --> codec["openssl_codec.rs<br/>RustCrypto · OpenSSL enc 호환 코덱"]
    ops --> config["config/openssl.rs · config.rs<br/>암호 문구 · LF 옵션"]
    config --> persistence["config/persistence.rs<br/>settings.json 평문 저장"]
    lifecycle["app/mod.rs · app/ops.rs<br/>시작 복원 · 전체 저장"] --> config
```

입력·결과는 메모리 전용이며 설정·로그에 기록하지 않는다. 위젯 재생성으로 지운 작업
텍스트의 undo 복원을 방지하고 입력 구독 수명을 작업 상태에서 소유한다. 사용법·보안 경계는
[README.md](README.md#openssl-enc-compatibility), 구현 단계는
[구현 이력](IMPLEMENTATION_HISTORY.md#ssl001-implementation-stage)을 참조한다.

## 구조 — 클립보드 히스토리

Windows 메뉴·수집 타이머는 `ClipboardState`를 통해 연결한다. 수집은 기본 꺼짐이며,
수집 허용 상태에서도 OS 형식·보호 마커·변경 번호·본문 크기를 먼저 확인한다.
실제 클립보드 본문 읽기와 PNG/파일 처리는 단일 백그라운드 작업이 소유하고, 테스트는
GPUI 메모리 클립보드와 주입한 메타데이터만 사용한다.

```mermaid
flowchart LR
    timer["app/startup.rs<br/>기능별 상태 복원 · 갱신 루프"] --> ops["app/clipboard_ops.rs<br/>동의 · 검색 · 선택 · 복사 · 삭제"]
    panel["window/clipboard.rs<br/>이력 우선 · 보관 정책은 하단"] --> ops
    ops --> worker["clipboard_ops/background.rs<br/>한 번에 한 작업 · 결과 반영"]
    worker --> os["clipboard_history/windows<br/>Win32 잠금 · 크기 제한 후 읽기"]
    worker --> domain["clipboard_history.rs<br/>제외 · 한도 · 고정 · 만료"]
    domain --> store["clipboard_history/storage.rs<br/>로컬 index · PNG · 정리"]
```

설정 계약은 `config/clipboard.rs`, 시작 복원은 `app/startup.rs`, 전체 설정 저장은
`app/ops.rs`가 소유한다. 검색어·선택·본문은 설정에 넣지 않는다. 기존 `config.rs`의
테스트는 `config/tests.rs`로 옮겨 설정 모델과 테스트 환경 격리 책임을 분리했다.
사용 안내와 검증 상태는 [README](README.md#클립보드-히스토리--e-001)·
[TODO](TODO.md)를 참조한다.

## 구조 — 빠른 실행기

`E-003`은 Windows 메뉴의 `ActivePanel::QuickLauncher`와 `LauncherState`로 연결한다.
신뢰 등록한 로컬 실행 파일·폴더·PowerShell 스크립트만 대상으로 하며, 단축키는 패널만
열고 등록 대상을 자동 실행하지 않는다. 전역 단축키는 기본 꺼짐이다.

```mermaid
flowchart LR
    lifecycle["app/startup.rs<br/>설정 복원 · UI 타이머"] --> ops["app/launcher_ops.rs<br/>등록 · 검색 · 선택 · 실행 확인"]
    panel["window/launcher.rs<br/>단일 스크롤 · 신뢰 등록 · 실행 상태"] --> ops
    ops --> hotkey["quick_launcher/hotkey.rs<br/>전용 메시지 스레드 · 등록/해제 · 충돌 보고"]
    hotkey --> navigate["app/launcher_ops.rs<br/>패널 전환 · 자기 앱 창 복원"]
    ops --> worker["app/launcher_ops.rs<br/>단일 실행 요청 작업 · 자식 상태 회수"]
    worker --> domain["quick_launcher.rs<br/>경로/유형 검증 · JSON argv · 실행 계획"]
    domain --> platform["quick_launcher/platform.rs<br/>고정 시스템 경로 · Win32 창 경계"]
    ops --> config["config/launcher.rs · config.rs<br/>등록 항목 · 단축키 설정"]
```

`quick_launcher.rs`는 자유 셸 명령 문자열 대신 검증한 대상과 개별 인수를 실행 계획으로
만든다. 스크립트는 매번 승인받고 고정 PowerShell의 `-File`로 실행한다. OS 단축키의
등록·해제는 같은 메시지 스레드가 소유하며, 충돌 시 다른 앱의 등록을 바꾸지 않는다.

`app/startup.rs`가 패널 진입 전에도 설정 복원·갱신을 연결하고, `app/ops.rs`가 전체 저장과
저장 오류 상태를 반영한다. 검색어·편집 초안·선택·실행 확인은 일시적 상태다.
`quick_launcher/tests.rs`는 실행 계획·격리 픽스처를, `app/launcher_ops/tests.rs`는 GPUI
등록·검색·선택·설정·배치 흐름을 담당한다. 실제 OS 단축키 테스트는
`quick_launcher/hotkey.rs`가 소유하며 GPUI 모의 이벤트와 구분한다.
메뉴·렌더 등록은 `app/state.rs`·`app/mod.rs`·`window/mod.rs`, 검증 초기 패널은
`app/validation.rs`·`Invoke-ClaudeVisualCheck.ps1`, 필수 수용 테스트 목록은
`Verify-Workspace.ps1`가 담당한다. 이 구조 설명은 제품·실제 OS 검증 통과 판정이 아니다.

## 구조 — 수동 스크린샷

`E-004`는 Windows 메뉴의 `ActivePanel::Screenshot`과 `ScreenshotState`로 연결한다.
모니터 목록 조회는 픽셀을 읽지 않고, 실제 캡처는 수동 버튼에서만 시작한다. 현재 이미지와
선택 영역은 메모리에만 두며 이미지 이력은 만들지 않는다. 자동 저장은 기본 꺼짐이다.

```mermaid
flowchart LR
    panel["window/screenshot.rs<br/>대상 · 미리보기 · 드래그 선택 · 내보내기"] --> ops["app/screenshot_ops.rs<br/>지연 입력 · 상태 · 수동 캡처 · 선택"]
    ops --> monitor["screenshot_ops/monitor.rs<br/>장치 신원 · 배치 검증 · 요청 생성"]
    ops --> worker["screenshot_ops/processing.rs<br/>백그라운드 자르기 · 미리보기 준비"]
    ops --> platform["screenshot_tool/platform<br/>범위 검증 · Windows DPI/GDI · RAII"]
    worker --> domain["screenshot_tool.rs · geometry.rs<br/>RGBA · 픽셀 한도 · PNG · 선택 좌표"]
    ops --> export["screenshot_ops/export.rs<br/>경로 선택 · PNG 저장 · 명시적 복사"]
    export --> storage["screenshot_tool/storage.rs<br/>새 파일만 생성 · 충돌 이름 · 부분 파일 정리"]
    seed["main.rs · screenshot_ops/validation.rs<br/>격리 폴더의 명시적 합성 PNG"] --> worker
```

`config/screenshot.rs`는 대상·저장 폴더·자동 저장 동의·모니터 신원/배치 결합만 저장한다.
`app/startup.rs`는 설정 복원, `app/ops.rs`는 전체 저장과 저장 오류,
`app/state.rs`·`app/mod.rs`·`window/mod.rs`는 메뉴·렌더 연결을 소유한다.
단일 모니터는 열거 순서 대신 장치 신원과 배치를 대조하고, 변경되면 다시 선택하게 한다.
캡처·자르기·픽셀 변환·PNG/파일 처리는 백그라운드 작업으로 보내며, GPUI 클립보드
쓰기/읽기 경계의 UI 스레드 비용은 별도로 남는다. 기존 파일은 덮어쓰지 않는다.

도메인·설정 테스트는 합성 이미지와 격리 경로를 사용하고, GPUI 테스트는 모의 클립보드와
합성 미리보기를 사용한다. 기본 Windows GDI 테스트는 창·화면 DC 없이 소유 메모리 DIB의
32bpp 색상 패턴으로 제품 `capture_rect`와 자원 해제를 8회 검증하도록 구성한다.
실제 데스크톱 합성·장치 열거·혼합 DPI 검증과 구분하며, 소유 팝업 테스트는 별도 승인 실행용이다.
`screenshot_ops/validation.rs`는 명시적 데이터 루트 내부의 제한된 PNG만 읽고
캡처·자동 저장·클립보드 경로를 호출하지 않는다. 하네스의 `ScreenshotSeed.ps1`가 이
합성 시드를 격리 세션으로 복사한다. 이 절은 구조 설명이며 검증 통과 판정이 아니다.

## 현재 소스 실측

**최종 측정**: 2026-12-18 · 전체 `app/src` 총 140개 파일 · 41,069줄

G-003: 사이드바 폭 회귀 테스트를 포함한 main 작업 트리 실측이다. 실행 결과는 [스플리터 검증 기록](VERIFICATION_RECORDS.md#g003-splitter-evidence)을 참조한다.

UX-008 main 통합 작업 트리에서 [최소 창·최대 사이드바 테스트 픽스처](../app/src/app/tests/compact.rs)와 [스크린샷 대상 선택 영역](../app/src/window/screenshot.rs)을 포함해 실측했다. [기능 검증 범위와 근거](VERIFICATION_RECORDS.md#ux008-evidence)는 구조 실측과 구분한다.

추적 여부와 무관하게 전체 `app/src/**/*.rs`를 열거하고 `Get-Content`로 실측했다.
E-004 신규 Rust 소스 19개와 중앙 연결 변경을 총계·소계·파일 표에 모두 포함한다.
UX-001 범용 명칭·컴팩트 사이드바와 최종 레이아웃 테스트 보강 후 현재 소스와 스크립트를
다시 실측해 파일 표·소계와 대조했다. 검증 범위는 [통합 검증 기록](VERIFICATION_RECORDS.md#ux-integration-evidence)을 따른다.
UX-003 실측에는 서비스 레이아웃 모듈, 회귀 테스트와 격리 실행 진입점이 포함된다.
이 수치는 맵 반환 시점의 스냅샷이다. 이후 소스 변경 시 다시 갱신하며, 구조 gate는
`Assert-ProjectStructure.ps1`의 실제 실행 결과로 판단한다. 구조 실측·검사를 제품 검증의
PASS로 표기하지 않는다.
화면 배치는 [README.md](README.md#virtualbox-workspace), 자동·실제 화면 검증과
해시별 당시 근거는 [검증 결과 기록](VERIFICATION_RECORDS.md#vde-026-workspace-evidence)을 참조한다.
현재 검증 절차와 열린 게이트는 [VERIFICATION.md](VERIFICATION.md), 문서별 책임과
구현 이력 경로는 [문서 등록부](README.md)가 정본이다.

## 크기 기준 — 줄 수는 증상이다

1,000줄 이상은 "파일이 길다"가 아니라 **책임 배치가 프로젝트 규모를 못 따라왔다**는 신호다.
따라서 조치는 파일 자르기가 아니라 **중복 제거 → 오배치 책임 이동 → (그래도 크면) 책임 단위 분할**
순서의 구조 리팩터링이다. ①~②만으로 임계값 아래로 내려가면 분할은 하지 않는다.

| 줄 수 | 상태 | 조치 |
| --- | --- | --- |
| 800 미만 | 🟢 정상 | — |
| 800~999 | 🟡 경고 | 다음 작업 전에 구조 리팩터링 |
| 1,000 이상 | 🔴 위반 | **즉시 리팩터링.** 다른 작업보다 우선 |

현재 실측에서 🔴 위반 **없음**, 🟡 경고 **5개**. 최대 파일은 915줄(`virtual_disk/vdi.rs`)이며, `app/virtual_disk_ops.rs`는 907줄이다. 사이드바 회귀 테스트를 `app/tests/layout/sidebar.rs`에 모아 `app/tests/layout.rs`는 경고 구간에서 벗어났다. 다음 구조 작업은 VDI 도메인·조작의 책임 증가를 먼저 검토한다.
줄 수와 무관하게 처리하는 중복 헬퍼는 아래 「중복 헬퍼 추적」에서 관리한다.

`scripts/Assert-ProjectStructure.ps1`가 이 측정값을 자동 대조한다. 소스 파일을 추가·삭제·
분할하거나 줄 수가 바뀌면 이 문서의 측정값을 같은 커밋에서 갱신해야 한다.
이 스크립트와 같은 전체 `app/src` 범위로 미추적 Rust 파일도 포함한다. 현재 실측값과
구조 gate 실행 결과는 구분한다.

### 줄 수 측정 명령

다음 명령은 추적 여부에 관계없이 전체 Rust 소스를 포함한다. 특정 기능의 허용 목록이나
미추적 파일 제외 규칙은 사용하지 않는다. 줄 수는 빈 줄을 포함한 `Get-Content` 기준이다.

```powershell
Get-ChildItem app/src -Recurse -Filter *.rs | ForEach-Object {
    [PSCustomObject]@{ Lines = (Get-Content $_).Count; File = $_.FullName }
} | Sort-Object @{ Expression = 'Lines'; Descending = $true }, File
```

```bash
wc -l $(find app/src -name '*.rs' | sort) | sort -rn
```

---

## 파일 목록

### 루트 (`app/src/`) — 3,058줄 / 13파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `main.rs` | 142 | 진입점 — 로거 설치 → 테마 시드 → 윈도우 오픈, `--service`/`--tray` 분기·기능 도메인 등록·명시적 합성 스크린샷 시드 연결·격리 서비스·광고 차단 미리보기의 초기 창 크기 적용 |
| `theme.rs` | 143 | 테마 모드 적용과 스위치 팔레트 최소 대비 보정·번들 테마 감사 테스트 |
| `config.rs` | 531 | `AppConfig`·동기화/로그/VDI 모델·주기 프리셋·사이드바 폭·서비스 목록 분할 폭·스크린샷 포함 기능별 설정 연결과 보정 |
| `config_layout.rs` | 103 | VDI 탐색기 트리·파일명 우선 열 폭 설정, 기본값·최소/최대 보정·구버전 역직렬화 기본값 |
| `logging.rs` | 560 | 롤링 파일 로거 (`log::Log` 구현, 테스트용 출력 경로 주입) |
| `sync_history.rs` | 223 | 동기화 완료 이력의 JSON 배열 저장·순서 보장·손상 파일 보존·개수/기간 보존·최신 목록 로드·소요 시간 계산 |
| `util.rs` | 139 | 도메인 주인이 없는 순수 헬퍼 — `format_interval`·`interval_to_secs`·`TimeUnit` |
| `openssl_codec.rs` | 152 | OpenSSL enc Salted__·AES-256-CBC·PKCS#7·EVP_BytesToKey 호환 코덱·무작위 salt·SHA-256/MD5·입력 제한과 안전 오류 |
| `timestamp.rs` | 218 | Unix 초·한국어/ISO 날짜 양방향 변환·UTC/KST·나노초 정밀도 제한·날짜 범위 가드와 순수 회귀 테스트 |
| `process_monitor.rs` | 226 | 프로세스 신원·정책·검색/정렬·CPU/메모리 스냅샷·종료 전 메타데이터 재확인 |
| `clipboard_history.rs` | 248 | 최근 텍스트/PNG 이력 모델·중복·민감 패턴·한도·고정·만료 정책 |
| `quick_launcher.rs` | 210 | 신뢰한 로컬 대상·유형/경로 검증·JSON argv·스크립트 승인·셸 문자열 없는 실행 계획·검색 |
| `screenshot_tool.rs` | 163 | RGBA 이미지·64M 픽셀/할당 한도·자르기·PNG 인코딩/픽셀 대조·BGRA 미리보기 변환 |

### 사용자 설정 저장 (`app/src/config/`) — 1,218줄 / 8파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `persistence.rs` | 275 | 설정 경로 우선순위·구형 JSON 말미 복구·손상 원본 보존·동시 갱신 직렬화·임시 파일 교체 저장·색상 모드/테마 선택 저장 |
| `openssl.rs` | 64 | `OpenSslConfig` 암호 문구/LF 기본값·구버전 호환·Debug 마스킹·설정 저장/재로드 회귀 |
| `timestamp.rs` | 8 | `TimestampConfig` UTC/KST 선택과 구버전 기본값 |
| `process.rs` | 81 | 정렬·갱신 주기·표시 개수 설정과 구버전/격리 저장 회귀 |
| `clipboard.rs` | 87 | 수집 동의·보관 한도·제외 문구 설정·기본 OFF·보정·Debug 마스킹 |
| `launcher.rs` | 139 | 신뢰 등록 항목·기본 OFF 단축키·조합/구형 설정 호환·경로/인수 Debug 마스킹과 설정 회귀 |
| `screenshot.rs` | 106 | 캡처 대상·폴더·기본 OFF 자동 저장·장치 신원/배치 설정·Debug 마스킹과 격리 저장 회귀 |
| `tests.rs` | 458 | 기존 설정 모델·저장·복원 회귀와 테스트 데이터 루트 격리 |

### 프로세스 모니터 (`app/src/process_monitor/`) — 424줄 / 3파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `termination.rs` | 113 | Windows 동일 핸들의 생성 FILETIME·경로·critical 검사 후 종료, RAII 핸들 해제 |
| `worker.rs` | 149 | 제한 명령 큐·한 번에 한 작업·백그라운드 샘플링/종료 결과 전달 |
| `tests.rs` | 162 | 필터/정렬·보호 정책·PID 신원 변경 거부·테스트 소유 자식 종료 |

### 클립보드 이력 (`app/src/clipboard_history/`) — 1,078줄 / 6파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `image_data.rs` | 29 | PNG 크기/픽셀/할당 상한 검증과 정규화 |
| `storage.rs` | 229 | 로컬 index·digest PNG의 제한 로드·원자 저장·만료/고아 파일 정리·손상 보존 |
| `tests.rs` | 376 | 합성 텍스트/PNG·보관 정책·제외·저장/재로드·손상·개인정보 경계 회귀 |
| `windows.rs` | 145 | OS snapshot 공통 유형/크기/변경 번호 사전·사후 검증과 테스트 주입 경계 |
| `windows/native.rs` | 155 | Win32 클립보드 RAII 잠금·마커·형식·GlobalSize 확인 후 제한된 본문 읽기 |
| `windows/tests.rs` | 144 | 본문 복사 전 크기/유형 차단·변경 번호 race·마커·UTF-16 제한 회귀 |

### 빠른 실행기 (`app/src/quick_launcher/`) — 713줄 / 3파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `hotkey.rs` | 264 | 전용 메시지 스레드의 단축키 등록·이벤트·충돌 보고·동일 스레드 해제와 OS 경계 테스트 |
| `platform.rs` | 107 | Windows 시스템 경로의 Explorer/PowerShell 선택·숨김 콘솔·자기 프로세스의 메인 창 복원 |
| `tests.rs` | 342 | 경로·신뢰·유형·인수·검색·스크립트 승인 정책과 격리 실행 픽스처 회귀 |

### 스크린샷 도메인 (`app/src/screenshot_tool/`) — 1,249줄 / 8파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `geometry.rs` | 94 | 미리보기 비율 맞춤·레터박스 제외·역방향 드래그·물리 픽셀 선택 범위 보정 |
| `storage.rs` | 115 | 기본 저장 폴더·PNG 신규 파일 생성·이름 충돌 회피·부분 출력 정리와 실패 회귀 |
| `platform.rs` | 127 | 모니터/요청 모델·장치 신원과 배치 검증·음수 원점 합집합·타깃별 캡처 경계 |
| `platform/windows.rs` | 321 | Windows 모니터 신원 열거·스레드 DPI 복원·GDI RAII·검증된 범위의 BitBlt/GetDIBits 캡처 |
| `tests.rs` | 216 | 합성 PNG/자르기 원본 보존·크기 한도·좌표/레터박스·모니터 합집합·격리 신규 저장 회귀 |
| `platform/tests.rs` | 110 | 합성 모니터의 순서/신원/배치 변경·재선택·누락/중복 장치 거부 회귀 |
| `platform/windows/tests.rs` | 75 | 창/화면 DC 없는 소유 메모리 32bpp 색상 패턴·제품 capture_rect·GDI 자원 해제 8회 회귀 |
| `platform/windows/owned_client_fixture.rs` | 191 | 별도 승인 실행용 소유 팝업/DIB 픽스처·제품 capture_rect 경계 회귀; 실제 데스크톱 검증 아님 |

### OpenSSL 코덱 테스트 (`app/src/openssl_codec/`) — 278줄 / 1파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `tests.rs` | 278 | 참조 구현의 SHA-256/MD5 fixture·고정 salt 일치·UTF-8/개행/공백·무작위 salt·잘못된 입력/키/패딩·바이트 제한 회귀 |

### VirtualBox 도메인 (`app/src/virtual_disk/`) — 5,147줄 / 10파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `mod.rs` | 462 | VDI·파티션·게스트 파일 항목 모델, 정규화된 게스트 경로·시간 메타데이터, `GuestFileSource`, 플랫폼 비의존 오류 계약 |
| `vdi.rs` | 915 | 표준 VDI 1.1 read-only 헤더·블록 맵·동적/고정 블록 읽기, 잠금·VM 사용·크기/mtime 안정성 가드 |
| `vdi/fixtures.rs` | 156 | 테스트 전용 합성 VDI·raw fixture 생성/export와 임시 파일 정리 — 운영 리더 본문과 분리 |
| `partition.rs` | 846 | read-only `PartitionSource` 경계, MBR·EBR·protective MBR·GPT 검색, 양쪽 CRC·LBA 범위 검증, NTFS 3.1 부트 섹터 판정 |
| `ntfs.rs` | 811 | 파티션 범위 `Read + Seek` 어댑터, NTFS 3.1 디렉터리·기본 데이터 스트림 읽기, 압축·암호화·범위·손상 오류와 속성·시간 보존, 고정/손상 픽스처 테스트 |
| `path_policy.rs` | 393 | 절대 대상 루트 기준 게스트 경로 매핑, Windows 예약 이름·경로 길이 검증, 게스트·호스트 리파스 포인트/심볼릭 링크 추적 차단 |
| `copy.rs` | 673 | `GuestFileSource` 선택 파일·폴더의 설정 청크 복사, 대상 부모 생성, 건너뜀·덮어쓰기·새 이름 충돌 정책, 메타데이터 결과 집계, 청크 단위 중지와 부분 파일 제거 |
| `copy/tests.rs` | 342 | 복사 엔진의 충돌·청크·중지·실패·부분 결과 정리 회귀 테스트 |
| `issues.rs` | 146 | 복사 오류 종류·안정 억제 키·부분 복사 보고서 연결과 항목별 알림 억제 상태 |
| `metadata.rs` | 403 | Windows 파일 속성·생성/접근/수정 시간과 비지원·권한 오류를 `MetadataFailure`로 수집 |

### 동기화 엔진 (`app/src/sync/`) — 2,159줄 / 6파일

순회·패턴·링크 안전 경계·원본 탐색을 책임별로 나눈다.

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `mod.rs` | 781 | 폴더 동기화 순회·진행 보고·중지·이어서 시작·미러 삭제 |
| `tests.rs` | 733 | 일반 복사·제외·중지·진행·미러 삭제 회귀 테스트 |
| `patterns.rs` | 86 | 상대 경로 제외 glob 매처 |
| `links.rs` | 195 | 원본 내부 링크 확인·대상 링크/정션 쓰기 차단·상대 링크 재생성·권한 오류 메시지 |
| `browse.rs` | 82 | 숨김·시스템 항목 포함 원본 직계 탐색·링크 내부 진입 차단 |
| `link_tests.rs` | 282 | Windows 링크·정션 Follow/Recreate·탈출·순환·대상 충돌 안전 회귀 |

### 앱 루트 (`app/src/app/`) — 11,162줄 / 31파일

`app.rs`(1,798줄)를 책임별로 분할한 결과다.

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `mod.rs` | 620 | `AppRoot`·용도별 그룹/32px 한 줄 메뉴/설명 툴팁·최상위 레이아웃·분할 폭 변경 시 앱 상태와 설정 파일 갱신·종료 복원/저장·서비스·광고 차단 미리보기 크기 함수 재노출; 시작 책임은 startup 모듈 소유 |
| `sync_ops.rs` | 592 | 동기화 작업 조작·원본 직계 탐색/제외 선택·링크 모드 저장·실행 큐·커서 무효화 |
| `interval.rs` | 313 | 주기 선택 상태(`IntervalPicker`)와 조작 — 프리셋 추가·삭제·드롭다운 동기화 |
| `events.rs` | 329 | `PlatformEvent` 채널 소비, 진행 상태·동기화 이력·감시 실패 강등 반영, 로그·토스트 유틸 |
| `background.rs` | 624 | 스캔 스레드와 동기화 스레드 (다중 광고 창 추적·복원·카카오톡 레이아웃 적용/복원·진행 이벤트 빈도 제한·중지·실행 위치·동기화 이력 영속화·실시간 watcher 연동) |
| `state.rs` | 385 | 순수 상태·이벤트 타입과 `ActivePanel`·`ToolGroup`·용도별 `NAV_TOOL_GROUPS` 및 공통/타깃별 메뉴 정의 · 선택한 로그 원문의 스냅샷 |
| `ops.rs` | 381 | 광고 차단·카카오톡 옵션·서비스·로그 조작·서비스 목록 갱신 시 이름 폭 캐시 무효화·분할 폭과 스크린샷 포함 설정 일괄 저장·저장 오류 상태 갱신·모의 테스트의 설정/로그 부작용 차단 |
| `openssl_ops.rs` | 159 | 일시적 입력/결과·마스킹 암호 위젯·입력 구독 수명·undo 이력 제거·변환·개별 설정 자동 저장과 오류 상태 |
| `inputs.rs` | 141 | 입력 위젯 지연 생성·제외 패턴 편집기·원본 탐색 초기화 |
| `ui_state.rs` | 104 | 기능별 UI 상태 — 광고 차단 본문 폭에 따른 목록/설정 전환, 서비스 본문 폭·설정 열림·가로 스크롤·분할 폭·이름 폭 캐시, 동기화 이력·원본 탐색 상태 |
| `virtual_disk_ops.rs` | 907 | VDI 경로 입력·read-only 열기·파티션 연결·지연 트리/게스트 목록/다중 선택·안전 오류·설정/열 너비/결과 상세의 일시적 표시 상태·오류 스크롤·기존 설정 저장 |
| `virtual_disk_copy.rs` | 564 | VDI 대상 폴더 입력·선택, 백그라운드 read-only 복사, 청크 단위 중지 요청, 진행·중지·완료 요약·항목별 오류 로그·미억제 토스트 게이트·탐색기 keymap·검증 자동 복사·검증 자동 중지·검증 전용 읽기 지연 |
| `watch.rs` | 303 | `notify` 재귀 watcher 소유·작업별 변경 이벤트 전달·2초 quiet debounce·감시 실패 중복 억제·작업 변경 시 정리 |
| `validation.rs` | 201 | 릴리스 화면 검증 전용 Screenshot 포함 초기 패널·VDI·파티션·게스트 경로·자동 중지·읽기 지연 시드; 사용자 설정에는 저장하지 않는 격리 입력·서비스·광고 차단 검증 패널과 초기 크기 선택(최소 920×480 / 기본 1000×700) · 동명 프로세스와 여러 줄 로그 합성 시드 · UX-008 대상 패널의 최소 창 미리보기 |
| `timestamp_ops.rs` | 119 | 타임스탬프 입력·시간대 자동 저장·양방향 변환·현재 시간·복사 조작 |
| `process_ops.rs` | 338 | 프로세스 입력·설정 저장·활성 패널 주기 갱신·선택/확인·결과/실패 상태 · 선택 경로의 무손실 텍스트 복사·미리보기 갱신 차단 |
| `process_ops/tests.rs` | 391 | GPUI 정렬·검색·주기·확인 취소·보호 실패·설정 복원·열/스크롤·도움말 폭/비겹침 수용 테스트 · 최소 창의 동명 행 구별·경로 복사·취소 및 합성 목록 유지 회귀 |
| `clipboard_ops.rs` | 605 | 수집 동의·설정 저장·검색·선택·복사·삭제·초기화와 디스크 정리 요청 |
| `clipboard_ops/background.rs` | 306 | 단일 작업의 OS bounded snapshot·PNG/이력 I/O·중복 수집의 만료 정리·결과 반영 |
| `clipboard_ops/tests.rs` | 567 | GPUI 동의·검색·고정·복사·삭제·만료 디스크 정리·초기화 baseline·복원·표시 회귀 |
| `startup.rs` | 260 | 앱 생성·서비스 패널로 시작 시 목록 갱신·서비스 목록 분할 폭과 스크린샷 포함 기능별 설정 복원·백그라운드 초기화·패널 진입 전 단축키 복원을 포함한 UI 갱신 루프 · 격리 상세 미리보기 시드 연결 |
| `launcher_ops.rs` | 517 | 지연 입력·신뢰 등록/편집·검색/선택·설정 저장·스크립트 확인·실행 요청 작업·자식 상태 회수·단축키 탐색 이벤트 |
| `launcher_ops/tests.rs` | 497 | GPUI 등록/검색/선택·편집/삭제·스크립트 취소·설정/일시 상태 분리·경로 선택 결과·배치/스크롤·등록 이름 최소 폭과 경로 비겹침·모의 단축키/메뉴 회귀 |
| `screenshot_ops.rs` | 386 | 캡처 상태·지연 입력·설정 저장·수동 캡처 작업·드래그 선택·이미지 수명/실제 그리기 경계와 오류 상태 |
| `screenshot_ops/monitor.rs` | 61 | 장치 신원/배치 기반 대상 선택·캡처 요청 검증·배치 변경 시 재선택 요구 |
| `screenshot_ops/processing.rs` | 61 | 선택 이미지의 지연 자르기·백그라운드 미리보기 준비·세대별 결과 반영 |
| `screenshot_ops/export.rs` | 237 | 폴더/저장 대화상자·신규 PNG 저장 작업·명시적 모의/제품 클립보드 복사와 픽셀 확인 |
| `screenshot_ops/validation.rs` | 265 | 명시적 격리 루트의 합성 PNG 제한 로드·경로/할당 가드·캡처/자동 저장 없는 미리보기 시드 |
| `screenshot_ops/tests.rs` | 531 | GPUI 합성 드래그/자르기·모의 복사·지우기·설정 복원·격리 저장/취소·모니터 변경·배치/스크롤 회귀. 최소 높이에서 페이지를 스크롤해 마지막 모니터를 선택하는 시나리오 포함 |
| `screenshot_ops/integration_tests.rs` | 127 | GPUI 기본 창/다중 모니터 미리보기 가시성·실제 그리기/fit 좌표 일치와 미리보기 내 포함·전역 저장/메뉴 연결·일시 이미지 미복원 회귀 |
| `screenshot_ops/validation/tests.rs` | 271 | 합성 시드의 명시 경로·탈출/형식/크기 차단·이미지 불변·자동 저장 없는 GPUI 미리보기 회귀 |

### GPUI 회귀 테스트 (`app/src/app/tests/`) — 4,605줄 / 18파일

테스트는 시나리오별 모듈과 공용 픽스처로 나뉘며, 공용 픽스처는 `mod.rs`가 소유하고 하위 모듈은
`use super::*`로 가져다 쓴다.
VDI 연결 픽스처 `loaded_virtual_disk_root`는 `virtual_disk.rs`에서 탐색 작업 화면 테스트에 공유한다.

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `compact.rs` | 133 | 최소 창의 사이드바 드래그·휠 도달성 공용 픽스처와 대시보드·마지막 메뉴 회귀 |
| `ux008_settings.rs` | 42 | 긴 설정 경로에서 조작 도달성과 저장 후 다시 읽은 값 검증 |
| `file_sync.rs` | 834 | 동기화 조작·진행·중지·섹션 너비·전역 스위치·감시 방식 UI 경계 |
| `file_sync_browse.rs` | 150 | 숨김·시스템 원본 항목 선택·링크 모드·원본 변경 시 stale 클릭 차단 |
| `file_sync_history.rs` | 59 | 이력 3행의 상태·건수·소요 시간 카드 경계, 최소 높이 마지막 행 스크롤 진입 |
| `layout.rs` | 756 | 스플리터/카드 경계·드래그·스크롤 끝 이동·설정 카드/회수 옵션·모의 설정 파일 미생성·서비스 목록 내부 스크롤과 분할 폭 저장/복원 회귀 |
| `layout/sidebar.rs` | 213 | 사이드바 그룹·32px 행·글자폭·선택/비선택 테두리·메뉴 전환·분할선 드래그 후 전체 저장과 새 창의 사이드바 폭 비교 |
| `layout/ad_compact.rs` | 103 | 좁은 창에서 긴 프로세스명·창 클래스의 원문 툴팁 경계, 활성 토글·설정 전환, 주기 취소 시 값·프리셋 보존, 추가 및 넓은 창 복귀를 검사하는 GPUI 회귀 |
| `interval.rs` | 230 | 주기 드롭다운·프리셋 추가/삭제·패널 간 공유 |
| `mod.rs` | 221 | 공용 픽스처 (`test_app_root`·`TestPlatform`·`refresh`·`click_debug_element` 등)·스크린샷 포함 모의 상태 초기화와 시나리오 모듈 등록 |
| `log_detail.rs` | 102 | 한 줄 로그 행·상세 끝까지 스크롤·원문/경로 분리 복사·목록 교체 후 선택 원문 유지 회귀 |
| `openssl.rs` | 287 | 공통 메뉴·키 입력/복사/붙여넣기·변환/지우기/undo·설정 재로드·저장 실패/재시도·지원 화면 크기/스크롤 회귀 |
| `theme.rs` | 110 | 테마 전환·설정 화면 Light/Dark 버튼 조작과 스위치 가시성 |
| `virtual_disk.rs` | 614 | VirtualBox 미연결 셸·게스트 탐색/선택·작업 화면 트리/목록 경계·접이식 열 폭/결과 상세·오류 억제·단축키·stale 목록·안전 안내 회귀와 연결 픽스처 |
| `virtual_disk_workspace.rs` | 245 | 탐색 공간 우선 배분·설정 왕복/선택 보존·최대 열 폭 스크롤/전체 저장·결과 오버레이 스크롤·긴 오류 높이 제한/스크롤·복사 중 변경 차단/중지 수용 테스트 |
| `auto_start.rs` | 140 | 자동 시작 상태별 버튼 및 재조회·확인 모의 회귀 |
| `layout/service_actions.rs` | 259 | 서비스 상태·권한별 호출 횟수와 삭제 확인 모의 회귀 |
| `timestamp.rs` | 107 | 양방향 변환 버튼·오류·시간대 저장/복원·지원 창 크기 경계 테스트 |

### 패널 (`app/src/window/`) — 7,090줄 / 24파일

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `service_mgr.rs` | 593 | Windows 서비스 목록·행 조작·목록 내부 가로 스크롤과 보기 설정(검색·필터·권한) 렌더링 |
| `service_mgr/layout.rs` | 156 | 본문 실측 폭에 따라 목록/설정 전환 또는 스플리터를 표시하고, 분할 폭을 저장하며 표시명·서비스명 글리프 폭으로 행 최소 폭을 계산·캐시 |
| `file_sync.rs` | 705 | 편의 기능 — 파일 동기화 작업·설정·실패·상태 표시줄 레이아웃 |
| `file_sync/browse.rs` | 182 | 제외 대상 선택용 직계 폴더·파일 탐색 UI |
| `file_sync/history.rs` | 127 | 최근 실행 이력 카드·상태/건수/소요 시간 문구 |
| `settings.rs` | 561 | 전역 설정 — 사용자 설정파일 경로·저장/열기·색상 모드/테마 선택 즉시 저장·로그 보관 정책 |
| `ad_block.rs` | 588 | 편의 기능 — 웹뷰 광고 차단 (상태·타겟 ↔ 스캔 주기·프로세스 추가·카카오톡 광고 자리 회수 옵션·좁은 본문의 목록/설정 전환·원문 툴팁) |
| `service_view.rs` | 235 | 시스템 — 자동 시작(작업 스케줄러) 등록·삭제·즉시 실행 |
| `ui.rs` | 352 | **공용 UI 프리미티브** — 배지·액션 버튼·토글 스위치·통계 타일·설정 행·선택 칩·로그 레벨 칸·폭 경계 |
| `dashboard.rs` | 170 | 개요 — 전체 상태 요약과 최근 활동 (플랫폼별 요약 카드 + 동기화 상태 배지) |
| `interval.rs` | 182 | 주기 선택 렌더 — 드롭다운 + 줄바꿈하는 직접 입력(값·단위·추가/취소) 행 + 등록된 프리셋 목록 |
| `log_view.rs` | 314 | 시스템 — 화면 로그 가상 리스트와 로그 파일 현황 · 한 줄 미리보기·원문 상세 스크롤·메시지와 무손실 경로 분리 복사 |
| `mod.rs` | 149 | 스크린샷 포함 패널 모듈 선언 + 균형/초기 폭 지정 스플리터·`scroll_pane` 레이아웃 헬퍼 |
| `openssl.rs` | 77 | OpenSSL enc 호환 단일 스크롤 작업 화면·암호 마스킹/표시·LF 토글·변환/지우기·편집 가능한 결과·평문 저장/보안 경고 |
| `virtual_disk.rs` | 351 | 편의 기능 — VDI 파일/파티션 설정 단계·연결 요약·복사 중 변경 차단·탐색 복귀·48px 오류 스크롤·full-height 화면 조합 |
| `virtual_disk/explorer.rs` | 593 | 가용 높이 기반 트리/파일 목록·현재 경로/행 선택/단축키·사용자 폭 설정·파일 목록 양방향 스크롤/전체 이름 툴팁 |
| `service_mgr/actions.rs` | 152 | 서비스 명령의 상태·권한 및 삭제 확인 시 재검사 |
| `service_view/controls.rs` | 163 | 자동 시작 조회·재조회·확인과 상태별 버튼 제어 |
| `virtual_disk/copy.rs` | 231 | copy footer의 대상 폴더/시작/중지/요약과 높이 112px absolute 보조 결과 오버레이·내부 스크롤·오류 억제 UI |
| `timestamp.rs` | 38 | Unix 초·날짜 입력과 변환·현재 시간·복사·시간대 선택 화면 |
| `process.rs` | 298 | 프로세스 검색/정렬·확인 영역·독립 행 도움말·이름 우선 목록과 CPU/메모리 공통 열 폭 · 선택 PID·전체 경로 표시와 복사·취소 |
| `clipboard.rs` | 277 | 수집 토글·검색/선택/이력 우선 배치·하단 보관 정책·스크롤 |
| `launcher.rs` | 259 | 단축키 상태·등록 항목 검색/선택·이름 최소 폭/별도 경로 행·로컬 경로 선택·신뢰 편집·스크립트 실행 확인의 단일 스크롤 화면 |
| `screenshot.rs` | 337 | 수동 대상/캡처·PreviewRect fit 좌표의 Canvas paint_image와 선택 오버레이·내보내기 우선/설정 하단 배치. 창 높이 480px 이하에서는 모니터 행을 모두 펼치고 페이지만 스크롤한다. 더 높은 창에서는 선택 영역을 최대 80px로 제한하고 넘치는 행은 내부에서 스크롤한다. |

### 플랫폼 (`app/src/platform/`) — 2,888줄 / 9파일

`windows.rs`(1,361줄)를 책임별로 분할한 결과다.

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `mod.rs` | 281 | `Platform` trait 정의 + 광고 창 후보 목록·상태 스냅샷·카카오톡 레이아웃 스냅샷/적용/복원 계약·서비스 타입, `NativePlatform` 타깃별 별칭 |
| `fallback.rs` | 59 | 비Windows `Platform` 구현 — 광고 차단 계열 미지원을 명시적으로 반환 |
| `windows/scm.rs` | 449 | Windows 서비스(SCM) 등록과 서비스 모드 실행 |
| `windows/services.rs` | 340 | 설치된 Win32 서비스 조회·시작·중지·삭제, 권한 확인 |
| `windows/tray.rs` | 274 | 시스템 트레이 아이콘과 메시지 루프 |
| `windows/window_ops.rs` | 719 | 타겟 프로세스 트리·최상위/명시적 자식 창 열거, 클래스 필터, 광고 팝업 후보 탐색, 창 상태 캡처·0×0 축소·복원 |
| `windows/kakao_layout.rs` | 382 | 카카오톡 기본 채팅창의 광고 팝업·슬롯·목록 지문 확인, 6개 HWND 크기 적용·부분 실패 역복원·동일 PID/클래스/부모/소유자/치수 확인 후 복원, live ignored 테스트 |
| `windows/mod.rs` | 208 | `WindowsPlatform` + `Platform` 구현, 다중 창 후보·상태 API와 카카오톡 레이아웃 API 연결, 하위 모듈 re-export |
| `windows/task_scheduler.rs` | 176 | 로그온 시 자동 시작(`schtasks`) |

### 빌드

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `app/build.rs` | 12 | `/MANIFEST:NO` 링커 인자 (gpui 임베드 매니페스트 중복 방지) |

### 테스트 픽스처

| 경로 | 크기 | 책임 |
| --- | ---: | --- |
| `app/testdata/ntfs-testfs1.img` | 2 MiB | `ntfs` 0.4.0 배포본에서 고정한 NTFS 3.1 read-only 탐색 원본 |
| `docs/TEST_FIXTURES.md` | — | 고정 이미지 출처·임시 VDI 생성·손상 복사본·격리 경로 계약 |

### 개발·검증 도구

| 파일 | 줄 | 책임 |
| --- | ---: | --- |
| `.github/agents/code-reviewer.agent.md` | 70 | 공통 Code Reviewer 역할 정본 — 읽기 전용 종합 검토·검증 증거·문서 정합성 |
| `.github/agents/docs-sync.agent.md` | 68 | 공통 Documentation Sync 역할 정본 — 관련 정본·작업 ID·근거 보존과 형식/내용 분리 검토 |
| `.claude/agents/code-reviewer.md` | 12 | Claude용 Code Reviewer 얇은 어댑터 |
| `.claude/agents/docs-sync.md` | 11 | Claude용 Documentation Sync 얇은 어댑터 |
| `.codex/agents/code-reviewer.toml` | 9 | Codex용 Code Reviewer 얇은 어댑터 |
| `.codex/agents/docs-sync.toml` | 9 | Codex용 Documentation Sync 얇은 어댑터 |
| `scripts/Verify-Workspace.ps1` | 309 | UX-001 사이드바·E-004·소유 메모리 GDI 포함 Rust/GPUI 필수 수용 테스트 등록(G-003 사이드바 드래그·전체 저장·창 다시 열기 포함, UX-008 최소 창의 대시보드·설정·스크린샷 포함, UX-006 프로세스 선택·로그 상세 포함, UX-004 광고 차단 폭 전환·UX-005 VDI 열 배치·UX-003 목록 내부 스크롤·분할 폭 저장/복원 포함)·모의 설정 파일 미생성·입력 상태 모의 회귀·하네스 구문 검사·해시 고정 handoff 생성 |
| `scripts/Test-SettingsPersistence.ps1` | 132 | 격리 실행파일을 두 번 시작·종료해 미리 지정한 사이드바 폭 등 설정 보존을 검사한다. 드래그 입력은 이 스크립트의 범위가 아니다. |
| `scripts/Invoke-ClaudeVisualCheck.ps1` | 937 | 격리 실행·합성 클립보드/PNG 시드·초기 패널·소유 창 캡처/입력·Start/Stop 복원 결과·인자 사전 검증·정리 예외 격리와 원오류 유지 |
| `scripts/visual-validation/DesktopInputState.ps1` | 99 | 입력 전 커서/포커스 상태·사용자 개입 감지·쓰기 직전 포커스 재검사·두 복원 생략 가드·조건부 복원 |
| `scripts/visual-validation/Test-DesktopInputState.ps1` | 266 | 모의 Start·Click·단축키, 사용자 개입과 복원 순서, 종료 실패 시 임시 폴더 보존과 원오류 유지 검증. 실제 OS 입력·프로세스 생성 없음 |
| `scripts/visual-validation/ScreenshotSeed.ps1` | 41 | 명시적 합성 PNG의 서명/크기 확인·격리 세션 신규 파일 복사·실패 시 자체 출력 정리 |
| `scripts/visual-validation/Test-ScreenshotSeed.ps1` | 44 | 합성 PNG 복사·바이트 일치·기존 파일/과대 크기/잘못된 헤더 거부의 파일 전용 회귀 |
| `scripts/Verify-AdWindowState.ps1` | 282 | 지정 PID와 앱 조상·자손의 최상위·선택적 자식 창 상태와 클래스 후보를 읽기 전용 점검(AD-002·AD-005 진단) |
| `scripts/Start-DesktopVisualValidation.ps1` | 126 | manifest 해시 검증 후 단일 임시 데이터 루트 격리 프로세스·세션 파일 생성과 실패 롤백 |
| `scripts/Stop-DesktopVisualValidation.ps1` | 75 | 기록된 검증 PID·시작 시각과 작업 전용 임시 루트만 검증 후 정리 |
| `.vscode/tasks.json` | 111 | IDE 전용 검증, Claude 로컬 시각 세션, ChatGPT 데스크톱 인계 준비 작업 |
| `installer/macos/build-app.sh` | 156 | macOS 유니버설 `.app` 번들·ad-hoc 서명·DMG 생성 (macOS에서만 실행). `GCT_CLEAN_INTERMEDIATE=1`이면 lipo 뒤 타깃별 중간 산출물 정리, DMG 임시 볼륨 크기 명시(hdiutil 자동 추정 부족으로 인한 `No space left on device` 방지) |
| `.github/workflows/release.yml` | 149 | `v*` 태그 → Windows·macOS 병렬 빌드 후 단일 Release 생성 |
| `.github/workflows/macos-build.yml` | 57 | push/PR마다 macOS check·test·패키징 — 비Windows cfg 경로의 **유일한** 검증 지점. 패키징 전 debug·타깃별 산출물을 지워 디스크 여유를 남긴다 |

> UX-002의 최종 `Get-Content` 실측에서 `Invoke-ClaudeVisualCheck.ps1` 본체는 937줄이다.
> 입력 상태·복원 함수는 `visual-validation/DesktopInputState.ps1`, 합성 PNG 시드의 파일 검증·복사는
> `visual-validation/ScreenshotSeed.ps1`가 따로 소유하며, 남은 본체는 하나의 Win32 시퀀스
> (P/Invoke 선언 → 세션 → 캡처 → 입력 → 정리)를 공유하고, 쪼개면 각 파일이 같은 `Add-Type`
> 블록과 세션 스키마를 중복 소유하게 되어 응집도가 깨진다.
> 정본의 「구조 리팩터링 기준 > 예외」 조항을 적용한다.

UX-002는 개발·검증 도구 변경으로 당시 Rust 실측 **130파일·38,343줄**을 유지했다.
모의 검증과 실제 OS 미실행 경계는 [UX-002 기록](VERIFICATION_RECORDS.md#ux002-evidence)을 따른다.

---

## 공용 유틸 인벤토리

**새 헬퍼를 만들기 전에 이 표를 먼저 본다.** 여기에 있는 것을 각 패널에서 다시 만들지 않는다.

| 소유 위치 | 항목 | 용도 |
| --- | --- | --- |
| `window/ui.rs` | `badge(label, Tone, Size, cx)` | 상태 배지. 폭 고정은 반환값에 `.w(px(..))` |
| `window/ui.rs` | `action_button(id, label, Size, ButtonStyle, on_click)` | 클릭 가능한 액션 버튼 |
| `window/ui.rs` | `toggle_switch(id, checked, cx)` | 테마와 상태에 맞는 대비 외곽선을 갖는 공용 스위치 |
| `window/ui.rs` | `stat_tile(label, value, cx)` | 숫자 하나를 강조하는 통계 타일(`flex_1` 포함) |
| `window/ui.rs` | `option_row(id, title, description, checked, on_click, cx)` | 제목·설명 + 토글 스위치 설정 행. `{id}-row`/`{id}` debug_selector 부여 |
| `window/ui.rs` | `choice_chip(id, label, selected, cx)` | 프리셋 선택 칩. 호출부가 `.on_click(cx.listener(..))`를 이어 붙인다 |
| `window/ui.rs` | `log_level_label(level, cx)` | 로그 한 줄의 레벨 칸. 레벨 → 색 매핑 포함, 폭 고정 + 줄바꿈 금지 |
| `window/ui.rs` | `Tone` | 배지 의미 색 — `Success`·`Warning`·`Info`·`Muted` |
| `window/ui.rs` | `ButtonStyle` | 버튼 의미 색과 기본 hover/border 정책 — `primary`·`neutral`·`secondary`·`danger`·`danger_outline`·`muted` |
| `window/ui.rs` | `Size` | 여백 — `Sm`(px_2 py_1) · `Md`(px_3 py_1) · `Lg`(px_4 py_2) |
| `window/mod.rs` | `balanced_split(id, left_min, right_min, left, right)` | 양쪽 최소 폭을 보장하며 가용 너비를 균형 있게 채우는 공용 스플리터 |
| `window/mod.rs` | `scroll_pane(id, handle, content)` | 자연 높이 컨텐츠가 넘칠 때 세로 스크롤 + 스크롤바 부여. **가로는 잠근다**(`overflow_x_hidden`) |
| `config.rs` | `carry_over_engine_progress(stored, jobs)` | UI 스냅샷 저장 시 엔진이 기록한 `last_run_unix`·`resume_cursor`를 디스크에서 되살린다 |
| `sync/mod.rs` | `SyncControl::resume_from(path)` | 끊긴 순회를 그 상대 경로부터 이어서 시작 (앞 구간만 건너뜀) |
| `theme.rs` | `change_theme` · `normalize_component_palette` | 테마 변경 후 스위치 트랙·썸 최소 대비 보정 |
| `config/persistence.rs` | `update_config(edit)` | 동시 변경을 직렬화하고 다른 값을 보존하는 설정 읽기-수정-쓰기 **단일 경로** |
| `config.rs`·`config/persistence.rs` | `data_dir` · `config_path` · `themes_path` · `logs_path` | 데이터 루트 하위 경로 계산 (`GPUI_CONVENIENCE_TOOLS_DATA_DIR`로 재지정 가능) |
| `config.rs` | `default_interval_presets` · `normalize_interval_presets` | 주기 프리셋 기본값(10·30·60초)과 정규화(중복 제거·오름차순) |
| `util.rs` | `format_interval(secs)` | 초 → `10초`·`1분`·`1분 30초`·`1시간` 표기. **모든 주기 표시는 이것만 쓴다** |
| `util.rs` | `interval_to_secs(amount, unit)` · `TimeUnit` | 사용자 입력 (값, 단위) → 초. 범위 밖이면 보여줄 사유를 반환 |
| `sync.rs` | `SyncControl` · `SyncProgress` | 동기화 엔진의 진행 보고·중지 제어 (보고 빈도 제한은 호출자 몫) |
| `app/state.rs` | `SyncRunning::counters` · `display_path` | 진행 표시줄 문자열 — 경로는 앞을 줄이고 파일명을 남긴다 |
| `logging.rs` | `now_hms` · `current_log_file` · `log_dir_stats` | 시각 문자열, 로그 파일 현황 조회 |
| `platform/windows/mod.rs` | `wide_null(&str)` | Win32 UTF-16 널 종단 문자열 변환 |

### 승격 위치 규칙

| 성격 | 소유 모듈 |
| --- | --- |
| GPUI 엘리먼트를 반환하는 UI 프리미티브 | `window/ui.rs` |
| 스크롤/레이아웃 래퍼 | `window/mod.rs` |
| 엘리먼트를 반환하지 않는 순수 함수 | 도메인 모듈(`config`·`sync`·`logging`) 우선, 없으면 `util.rs` *(아직 없음)* |
| Win32 래퍼 | `platform/windows/mod.rs` |

패널 파일(`window/<기능>.rs`)에는 **그 기능 고유의 도메인 지식이 든 헬퍼만** 남긴다.

---

## 중복 헬퍼 추적

판정: 2개 파일 = 후보, **3개 파일 이상 = 즉시 승격**(발견한 작업에서 바로 처리),
한 파일 내 동일 체인 3회 이상 = 그 파일 안에서 추출.

| 중복 | 위치 | 판정 | 상태 |
| --- | --- | --- | --- |
| 필터 행 | `service_mgr.rs` 상태 필터(`px_3 py_2` + 개수 배지 2단 구성) | 🟢 1곳 | 칩과 형태가 달라 승격 대상 아님. 배지가 붙는 변형이 하나 더 생기면 재검토 |

현재 추적 중인 **승격 후보 없음**. 선택 칩 패딩 차이는 아래 「리팩터링 이력」의
2026-07-30 주기 UI 작업에서 `ui::choice_chip`으로 통일하며 해소했다.

**해소됨** — `ui::stat_tile`·`ui::option_row`·`ui::choice_chip`으로 승격하며 원본 정의를 모두
삭제했다. `ad_block.rs stat_card`(색 인자 6개)와 `dashboard.rs stat_tile`은 색 전달 방식만
달랐고, 토글 행은 `file_sync`·`settings`·`ad_block` **3개 파일**(즉시 승격 기준), 프리셋 칩은
`ad_block`·`file_sync`·`settings` **3개 파일**에 같은 스타일 체인이 복제돼 있었다.

**「초 단위 간격 표기」 판정 정정 (2026-07-30)** — 한때 "합치면 화면이 바뀌므로 승격 대상이
아니다"라고 적었으나, 이는 잘못된 기준이었다. **같은 값을 화면마다 다르게 찍는 것 자체가
결함**이므로 화면 변경은 보류 사유가 되지 않는다. `util::format_interval`로 통일했고,
이 판단 기준은 정본의 「구현 기준」 첫 항목에 규칙으로 올렸다.

**로그 레벨 칸** — 대시보드 64px·로그 패널 72px로 갈려 있었고 좁은 쪽에서 `SUCCESS`가 두 줄로
접혀 잘렸다. 레벨 → 색 매핑까지 두 곳에 복제돼 있어 `ui::log_level_label`로 승격했다(2곳이지만
한쪽이 실제로 깨져 있어 즉시 처리).

**이름이 다르다고 다른 헬퍼가 아니다.** `badge`/`state_badge`, `stat_card`/`stat_tile`처럼
한쪽은 색을 인자로 받고 한쪽은 `cx.theme()`에서 읽는 정도의 차이는 같은 헬퍼로 본다.
승격 시 **`cx.theme()`를 직접 읽는 형태**를 기본으로 하고(호출부마다 토큰을 넘기면 의미 매핑이
흩어진다), 구현이 미세하게 다르면(`px_2` vs `px_3`) 통일 대상을 정하되 **그 통일은 별도 커밋**으로
분리한다. 승격 후 **원본 정의는 반드시 삭제한다.**

### 승격 전 덮어쓰기 기록

`ButtonStyle`의 `border`/`hover`/`no_hover` 덮어쓰기는 **승격 전 화면을 그대로 두기 위한 것**이며,
G-001에서 제거했다. 아래 표는 변경 전 의도와 통일 판단을 보존하는 기록이다.

| 화면 | 덮어쓰기 | 원래 모습 | 통일안 |
| --- | --- | --- | --- |
| `file_sync` 버튼 8개 | `.hover(border)` / `.border(primary_hover)` / `.border(danger_active)` | 테두리 색 = hover 색 | 공용 생성자 기본값 사용 |
| `service_view` 버튼 4개 | `.border(t.border).no_hover()` | hover 반응 없음 | 공용 생성자 기본 hover 사용 |
| `service_mgr` 시작 버튼 | `.border(border).hover(secondary_hover)` (비활성 시) | 비활성도 테두리 유지 | `ButtonStyle::muted` 기본값 유지(테두리·hover 없음) |

G-001 판단: `muted`는 비활성 의미이므로 테두리와 hover를 추가하지 않고, 나머지는 각
`ButtonStyle` 생성자의 기본 상호작용을 사용한다.

---

## 측정 제외

| 대상 | 사유 |
| --- | --- |
| `app/assets/themes/*.json` | 데이터 파일 (테마 21종) |
| `Cargo.lock` | 자동 생성 |
| `target/` | 빌드 산출물 |

---

## 리팩터링 이력

| 날짜 | 대상 | 종류 | 이전 | 이후 | 비고 |
| --- | --- | --- | ---: | --- | --- |
| 2026-10-21 | `app/mod.rs`·`app/startup.rs`·`config.rs`·`config/tests.rs` | E-001 통합 시 시작/설정 테스트 책임 이동 | 앱 루트 823줄·설정 960줄 | 앱 루트 588줄·시작 248줄·설정 512줄·설정 테스트 452줄 | 기준 커밋 대조로 기존 설정 복원·루프·Drop 보존; 검증은 [E-001 기록](VERIFICATION_RECORDS.md#e001-evidence) 참조 |
| 2026-09-17 | 프로젝트 문서 | 정본 디렉터리 통합 | 루트 문서 5개 + 에이전트 규칙 중복 | `docs/` 5개 정본 + 루트 에이전트 어댑터 | 공통 내용은 `DEVELOPMENT_GUIDE.md`로 통합하고 어댑터에는 표면별 주의사항만 유지 |
| 2026-09-17 | `virtual_disk/mod.rs` | VDE-003 도메인 경계 추가 | VirtualBox 탐색 모델 없음 | 403줄의 플랫폼 비의존 모델·읽기 계약·오류 분류 | VDI 실제 파서와 GPUI 화면은 VDE-004 이후 연결 |
| 2026-09-21 | `virtual_disk/vdi.rs` | VDE-004 VDI 블록 리더 추가 | VDI 헤더·블록 맵 구현 없음 | 512줄의 read-only 헤더·맵 검증·동적/고정 블록 읽기 | 파티션·NTFS·잠금 안정성은 VDE-005~008에서 연결 |
| 2026-09-21 | `virtual_disk/vdi.rs` | VDE-005 안전 가드 추가 | 파일 잠금·원본 변경·실행 중 VM 대조 없음 | 782줄의 잠금 표식·환경변수 기반 VBoxManage 조회·크기/mtime 스냅샷·read-only 핸들 검증 | 800줄 주의 구간에 접근했으므로 VDE-006 전에 책임 단위 분할 후보를 검토 |
| 2026-09-21 | `virtual_disk/partition.rs` | VDE-006 MBR/GPT 파서 추가 | 파티션 검색 구현 없음 | 729줄의 MBR·EBR·GPT 양쪽 CRC·범위 검증과 `PartitionSource` 어댑터 | NTFS 파일시스템 판정은 VDE-007~008에서 연결 |
| 2026-09-21 | `virtual_disk/ntfs.rs` | VDE-007 NTFS 읽기 전용 어댑터 추가 | NTFS 디렉터리·스트림 접근 구현 없음 | 507줄의 파티션 범위 `Read + Seek`, NTFS 3.1 열거·기본 스트림 읽기·속성 보존과 env 주입 이미지 테스트 | 압축·암호화·항목별 오류 억제는 VDE-008에서 연결 |
| 2026-09-21 | `virtual_disk/ntfs.rs`·`virtual_disk/mod.rs` | VDE-008 NTFS 오류 경계 추가 | 파일 경로 없는 공통 오류와 압축·암호화 스트림 무방비 읽기 | `GuestEntry` 경로 래퍼, 파티션 범위 재검증, 압축·암호화 플래그 차단, 손상 메타데이터·원본 변경 보존, 오류 단위 테스트와 손상 이미지 테스트 | 항목별 복사 실패 알림은 VDE-012, 고정 손상 픽스처는 VDE-018에서 연결 |
| 2026-09-21 | `virtual_disk/path_policy.rs`·`virtual_disk/mod.rs` | VDE-009 호스트 경로 안전 매핑 추가 | 게스트 경로를 호스트 복사 대상에 연결하는 안전 경계 없음 | 절대 대상 루트, Windows 예약 이름·금지 문자·UTF-16 길이 제한, 게스트 리파스 포인트와 기존 호스트 링크 추적 차단, 6개 정책 테스트 | 실제 파일 복사·충돌·속성·오류 알림 연결은 VDE-010~012에서 수행 |
| 2026-09-21 | `virtual_disk/path_policy.rs`·`virtual_disk/copy.rs` | VDE-010 복사 엔진과 경로 정책 분리 | 경로 정책과 복사 엔진이 한 파일에 모여 952줄 경고 구간에 접근 | 경로 정책을 334줄 모듈로 분리하고 복사 엔진을 629줄로 유지, 청크 복사·부모 생성·건너뜀·덮어쓰기·새 이름 충돌과 13개 테스트 추가 | 파일 속성·항목별 실패 알림은 VDE-011~012에서 연결 |
| 2026-09-21 | `virtual_disk/metadata.rs`·`virtual_disk/ntfs.rs`·`virtual_disk/copy.rs` | VDE-011 메타데이터 적용 추가 | 게스트 속성과 시간 정보가 호스트 복사 결과에 반영되지 않음 | NTFS 생성·수정·접근 시간 모델링, Windows 속성·생성 시간·접근/수정 시간 적용, 비지원·권한 실패 수집, 5개 테스트 | 실제 VDI 이미지의 모든 메타데이터 조합과 UI 알림 연결은 VDE-019·VDE-012에서 후속 검증 |
| 2026-09-21 | `virtual_disk/issues.rs`·`virtual_disk/copy.rs` | VDE-012 오류 수집 도메인 경계 추가 | 복사 실패가 전체 작업 중단으로만 전달되고 반복 알림 억제 계약이 없음 | 오류 종류 분류, 형제 항목 계속 처리, `CopyReport.issues`, 경로·종류 기반 안정 억제 키와 중복 알림 차단, 11개 관련 테스트 | GPUI 토스트/로그 연결과 억제 상태 영속화는 VDE-013~019 후속 작업 |
| 2026-09-21 | `app/state.rs`·`app/virtual_disk_ops.rs`·`window/virtual_disk.rs`·`app/tests/virtual_disk.rs` | VDE-013 오프라인 VDI 탐색기 셸 추가 | VirtualBox 도메인이 GPUI 네비게이션과 연결되지 않음 | `ActivePanel`·`NAV_TOOLS` 등록, VDI 경로 입력, read-only VDI/파티션 검색, NTFS 선택 연결, 게스트 루트 경로·새로고침 카드, GPUI 회귀 테스트와 920/1280px 실제 캡처 | 실제 VDI 이미지 성공 경로와 파일 목록 E2E는 VDE-019에서 수행 |
| 2026-09-21 | `app/virtual_disk_ops.rs`·`window/virtual_disk.rs`·`app/tests/virtual_disk.rs` | VDE-014 탐색기 목록 조작 추가 | VDI 셸에 파일 행 조작과 경로 이동이 없음 | 숨김·시스템 항목을 필터링하지 않는 목록 행, 파일 종류·속성·크기 표시, 폴더 더블클릭, 상위 이동, Ctrl/Shift 선택 집합, 선택 카운트와 GPUI 상위 액션 회귀 테스트, 920/1280px 실제 캡처 | 실제 VDI 파일 행·숨김 항목·범위 선택 상호작용은 VDE-019와 VDE-016에서 검증 |
| 2026-09-21 | `app/virtual_disk_copy.rs`·`window/virtual_disk.rs`·`app/events.rs` | VDE-015 연속형 복사 작업 연결 | 탐색 목록에 대상 폴더·복사 진행 상태가 없음 | 대상 폴더 입력/네이티브 선택, 작업 스레드의 read-only VDI 재연결, 진행 이벤트·원자 중지 요청·완료/실패 요약, 단일 `scroll_pane` 복사 카드, 1000/920/1280px 실제 캡처 | 실제 이미지 복사 결과와 대용량 디렉터리 중지 세분화는 VDE-019에서 검증 |
| 2026-09-21 | `app/virtual_disk_ops.rs`·`window/virtual_disk.rs`·`app/tests/virtual_disk.rs` | VDE-017 안전·지원 상태 안내 | 실행 중 VM·잠금·미지원 파일시스템이 일반 읽기 실패와 구분되지 않음 | read-only 안전 경계 카드, 실행 중 VM/잠금 전용 오류, NTFS 3.1 지원 범위 안내, 미지원 파티션 경고, GPUI 상태 렌더 테스트와 920/1000/1280px 실제 캡처 | 실제 VBoxManage 실행 중 VM·미지원 이미지 E2E는 VDE-019에서 검증 |
| 2026-09-22 | `app/src/virtual_disk/partition.rs`·`app/src/virtual_disk/ntfs.rs`·`app/src/app/virtual_disk_ops.rs`·`app/src/window/virtual_disk.rs`·`docs/VIRTUAL_DISK_BACKENDS.md` | VDE-022·023 TACS VDI 진단과 VDI 파일 선택 | 실제 `TACS_1.vdi`가 열리지만 GPT 파티션이 모두 `미지원/미확인`으로 표시되고 경로를 직접 입력해야 함 | VDI 메타데이터·GPT 타입·`-FVE-FS-` 부트 시그니처를 읽기 전용으로 분석해 MSR·BitLocker 상태를 별도 표시; `PathPromptOptions` 파일 대화상자와 `찾아보기` 버튼 추가; 전체 테스트 163 passed·4 ignored 및 release 캡처 `vde022-final-095347.png` 확인 | 실제 파일 대화상자 선택 입력과 독립 Visual Reviewer는 포그라운드 안전 경계로 후속; 최신 구조 56개 파일·21,607줄·최대 846줄 |
| 2026-09-21 | `virtual_disk/partition.rs`·`virtual_disk/vdi.rs`·`virtual_disk/ntfs.rs`·`app/testdata/ntfs-testfs1.img` | VDE-018 고정 NTFS/합성 VDI 검증 | 실제 이미지에 연결된 파티션의 파일시스템 판정과 원본 불변성 통합 증거 없음 | MBR 파티션의 NTFS 3.1 부트 섹터 판정, 고정 NTFS read-only 열거, 손상 복사본 거부, 합성 동적 VDI에서 파티션·루트·파일 읽기 및 VDI 바이트 불변성 테스트 | GPUI 파일 행·키보드·복사 UI E2E는 VDE-019에서 검증 |
| 2026-09-21 | `app/virtual_disk_ops.rs`·`app/tests/virtual_disk.rs` | VDE-019 GPUI 목록·복사 상태 수용 테스트 착수 | 실제 파일 목록을 주입할 UI 테스트 seam과 복사 상태 렌더 검증이 없음 | `GuestFileSource` trait object 테스트 경계, 숨김·시스템 항목 포함 목록 렌더와 Ctrl+A 선택, 복사 진행·중지·실패 요약 카드 GPUI 테스트 2개 추가; 전체 137 passed·4 ignored | 실제 VirtualBox 패널 캡처·foreground 입력·복사 대상 E2E는 VDE-019 잔여 |
| 2026-09-22 | `app/src/app/mod.rs`·`app/src/app/virtual_disk_ops.rs`·`app/src/app/virtual_disk_copy.rs`·`app/src/virtual_disk/vdi.rs`·`app/src/window/virtual_disk.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1` | VDE-019 격리 합성 VDI 릴리스 E2E 보강 | 기존 하네스가 VirtualDisk 초기 패널과 실제 VDI 시드·복사 대상 검증을 지원하지 않음 | `-SeedVdi`·`-AutoCopyVdi`·`-InitialPanel VirtualDisk`와 검증 전용 환경 변수를 추가하고, 합성 NTFS VDI를 실제 release 앱에서 열어 숨김/시스템 항목 17개·937,234바이트 복사와 손상 항목 사유를 확인; 캡처 2건·전체 152 passed·4 ignored·Clippy 기존 경고 7건·53개 파일·20,690줄 기준 지도 갱신 | 실제 VBox 생성 VDI와 독립 Visual Reviewer는 VDE-019 잔여; 구현 commit `87937dc` push 완료 |
| 2026-09-21 | `docs/VIRTUAL_DISK_BACKENDS.md` | VDE-021 실행 중 VM 백엔드 설계 검토 | `guestcontrol`을 오프라인 VDI 경로와 혼용할 위험과 실제 명령·자격 증명 경계 미정 | 당시 Oracle 명령 계약과 분리 방안을 기록 | 2026-09-29 실행 중 VM 파일 접근 미채택 결정으로 설계만 보존 |
| 2026-09-22 | `app/src/sync/tests.rs`·`app/src/config.rs`·`docs/PROJECT_MAP.md` | T-001·T-002 회귀 테스트와 구조 지도 실측 갱신 | 읽기 전용 대상 덮어쓰기와 `update_config` 필드 보존을 전체 테스트에서 보장하지 않음; 일부 모듈 줄 수가 이전 기록과 불일치 | 두 회귀 테스트 추가, 격리 설정 경로 검증, 전체 139 passed·4 ignored·Clippy 기존 경고 7건, 50개 파일·19,486줄 기준으로 지도 갱신 | 전체 `cargo fmt --check`는 기존 baseline 불일치로 별도 보류; 기능 변경 없이 테스트·문서만 반영 |
| 2026-09-22 | `app/src/window/ui.rs`·`file_sync.rs`·`interval.rs`·`service_mgr.rs`·`service_view.rs`·`app/mod.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1` | G-001 버튼 스타일 덮어쓰기 정리 | 패널별 `border`·`hover`·`no_hover` 덮어쓰기로 공용 버튼 의미가 화면마다 달랐고 확장 메서드가 dead-code가 됨; foreground 안전 차단으로 패널 전환 캡처가 불가능했음 | 세 패널을 생성자 기본값으로 통일하고 확장 메서드 제거, 검증 전용 `-InitialPanel FileSync`·`-InitialPanel AutoStart` 경로 추가, 관련 GPUI 테스트·전체 145 passed·4 ignored·Clippy 기존 경고 7건, 52개 파일·20,101줄 기준 지도 갱신 | 격리 release 파일 동기화 캡처 `g001-file-sync-013019.png`·자동 시작 캡처 `g001-auto-start-013004.png` 성공, processCount=0·sessionCount=0; 독립 Visual Reviewer는 후속 |
| 2026-09-22 | `Cargo.toml`·`app/Cargo.toml`·`Cargo.lock` | D-009 notify 직접 의존성 승격 | 실시간 감시 예정 기능이 `gpui-component`의 전이 의존성에만 기대고 있어 앱의 의존성 계약이 불명확함 | workspace/app에 `notify 7` 직접 의존성을 선언하고 lockfile을 갱신, `cargo check --locked`·전체 145 passed·4 ignored·Clippy 기존 경고 7건·직접 `cargo tree` 확인; 실시간 감시 동작은 D-010~D-013에서 구현 | 앱 동작 변경 없이 Cargo 경계만 고정; commit `0315bbd` push 완료 |
| 2026-09-22 | `app/src/config.rs` | D-010 동기화 감시 방식 스키마 | 작업별 감시 방식이 설정 모델에 없어 주기 모드와 실시간 모드를 구분할 수 없음 | `WatchMode::{Interval, Realtime}`·`SyncJob.watch_mode`·구버전 기본값·snake_case 왕복 테스트 추가, 전체 146 passed·4 ignored·Clippy 기존 경고 7건, 52개 파일·20,141줄 기준 지도 갱신 | 실제 이벤트·디바운스·설정 UI는 D-011~D-013에서 구현; commit `15e9765` push 완료 |
| 2026-09-22 | `app/src/app/watch.rs`·`app/src/app/background.rs`·`app/src/app/tests/file_sync.rs` | D-011 실시간 파일 감시·디바운스 | 실시간 감시 스키마만 있고 변경 이벤트를 동기화 실행으로 연결하지 않음 | `notify` 재귀 watcher, 작업별 2초 quiet debounce, 경로·작업 변경 시 watcher 정리, 실제 임시 폴더 파일 변경 통합 테스트와 디바운스 단위 테스트, 전체 151 passed·4 ignored·Clippy 기존 경고 7건, 53개 파일·20,606줄 기준 지도 갱신 | 구현 커밋 `e68a3f6` push 완료 |
| 2026-09-22 | `app/src/app/watch.rs`·`app/src/app/state.rs`·`app/src/app/events.rs`·`app/src/app/tests/file_sync.rs` | D-012 감시 실패 자동 강등 | watcher 생성·경로 등록 실패가 반복되거나 작업이 실시간 모드에 남을 수 있음 | 작업별 실패 중복 억제, `SyncWatchFallback` 이벤트, `Interval` 강등·설정 저장·WARN 로그·경고 토스트, 단위·GPUI 회귀 테스트, 전체 151 passed·4 ignored·Clippy 기존 경고 7건 | 구현 커밋 `e68a3f6` push 완료 |
| 2026-09-22 | `app/src/window/file_sync.rs`·`app/src/app/tests/file_sync.rs`·`scripts/Verify-Workspace.ps1` | D-013 감시 방식 선택 UI | 사용자가 작업별 주기/실시간 방식을 선택할 수 없음 | `실시간 감시` 토글, 실시간 모드의 주기 선택 숨김, 작업 카드 상태 표시, 필수 GPUI 20개와 릴리스 `CLAUDE_LOCAL` 캡처 `d011-realtime-panel-015924.png`, processCount=0·sessionCount=0 | 구현 커밋 `e68a3f6` push 완료 |
| 2026-09-22 | `app/src/app/ui_state.rs`·`app/mod.rs`·기능별 참조 호출부 | G-002 `AppRoot` 기능 상태 묶음 | 서비스·동기화·광고 스크롤과 작업 상태가 루트 엔티티 필드에 혼재해 소유 경계가 흐림 | GPUI 엔티티는 하나로 유지하고 `ServiceState`·`SyncState`·`AdBlockState` 일반 구조체로 상태 소유권 분리, 전체 139 passed·4 ignored·Clippy 기존 경고 7건, 51개 파일·19,496줄 기준 지도 갱신 | 동작 변경 없는 구조 리팩터링; 실제 화면 검증은 UI 동작 변경이 없어 N/A |
| 2026-09-22 | `app/src/config.rs`·`app/src/app/mod.rs`·`app/tests/mod.rs` | G-003 스플리터 폭 영속화 | 앱 재시작 시 사용자가 조정한 사이드바 폭이 기본 240px로 돌아감 | `sidebar_width` 설정 필드·200~360px 보정, `ResizableState::sizes()` mouse-up 저장, 시작 시 복원, 설정/GPUI 회귀 테스트·전체 140 passed·4 ignored·Clippy 기존 경고 7건, 51개 파일·19,558줄 기준 지도 갱신 | 격리 release 기본 캡처 `g003-default-003709.png`·320px 시드 복원 캡처 `g003-restored-width-003742.png` 성공; 하네스가 divider 드래그를 지원하지 않아 실제 저장 콜백과 독립 Visual Reviewer는 후속 |
| 2026-09-22 | `app/src/config.rs`·`app/src/app/mod.rs`·`app/src/app/virtual_disk_ops.rs`·`app/src/app/virtual_disk_copy.rs`·`app/src/window/virtual_disk.rs`·`app/src/app/tests/virtual_disk.rs` | VDE-012 GPUI 오류 알림 연결 | 도메인 오류 보고는 있었지만 화면 상세 로그·반복 알림 억제 상태·항목별 UI 조작이 연결되지 않음 | 항목별 상세 로그, 미억제 오류에만 반복 토스트, 요약 카드의 억제/재표시 버튼, `AppConfig` 저장·복원, 관련 GPUI 직접 상태 전환 테스트와 전체 140 passed·4 ignored·Clippy 기존 경고 7건, 51개 파일·19,707줄 기준 지도 갱신 | 격리 release 기본 캡처 `vde012-default-004932.png` 성공; 실제 VDI 오류 카드·버튼 click dispatch·복사 대상 E2E는 실제 이미지/하네스 제약으로 미확인하며 VDE-019에서 후속 |
| 2026-09-22 | `app/src/sync/mod.rs`·`app/src/sync/tests.rs` | D-017 심볼릭 링크 건너뜀 계상 | 심볼릭 링크·정션을 복사하지 않으면서 실패로 집계해 정상 동기화와 오류가 섞임 | 링크를 따라가지 않고 `skipped`로 계상하며 진행 콜백에 반영, 실제 Windows 심볼릭 링크 회귀 테스트와 전체 141 passed·4 ignored·Clippy 기존 경고 7건, 51개 파일·19,731줄 기준 지도 갱신 | 현재 정책은 안전 `Skip` 고정이며 `Follow`·`Recreate` 옵션과 권한 범위는 사용자·제품 판단으로 D-014~016에 남김; commit `6cf305c` push 완료 |
| 2026-09-22 | `app/src/config.rs`·`app/src/sync/mod.rs`·`app/src/sync/tests.rs` | D-015 링크 처리 모드 스키마 경계 | 링크 정책을 확장할 때 설정·엔진·구버전 복원 계약이 없으면 미구현 모드가 조용히 무시될 수 있음 | `SymlinkMode::{Skip, Follow, Recreate}`·`SyncJob.symlink_mode`와 snake_case/구버전 Skip 테스트 추가; Follow/Recreate는 명시적 실패로 남김; 전용 테스트·cargo check·git diff --check 통과, 53개 파일·20,789줄 기준 지도 갱신 | 실제 Follow/Recreate·UI 옵션은 원본 루트 탈출·순환 링크·권한 정책 판단 후 D-014·D-016에서 구현; commit `38dddb3` push 완료 |
| 2026-09-22 | `app/src/virtual_disk/vdi.rs`·`app/src/virtual_disk/partition.rs`·`app/src/virtual_disk/ntfs.rs`·`app/src/app/mod.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1` | VDE-019 실제 VirtualBox VDI 릴리스 E2E와 표준 헤더 수정 | 앱 파서가 VirtualBox 표준 헤더의 블록 필드를 4~8바이트 앞에서 읽어 실제 VDI를 거부함 | 표준 VDI 1.1 오프셋으로 파서·fixture writer를 수정하고 raw NTFS fixture export를 추가; VBoxManage 7.2.14 `convertfromraw` VDI를 release 앱에서 열어 17개·937,234바이트 복사와 손상 항목 요약을 확인; 전체 155 passed·4 ignored, VDI 60 passed·2 ignored, 캡처·정리 증거 기록 | 외부 키보드 입력·독립 Visual Reviewer는 후속; 당시 Guest Control VM 후속 검토는 2026-09-29 미채택, implementation commit `bed5914` push 완료 |
| 2026-09-22 | `app/testdata` export fixture·`scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/VERIFICATION.md` | VDE-019 릴리스 재검증과 합성 fixture 갱신 | 기존 검증용 합성 VDI가 이전 헤더 계약으로 남아 최신 릴리스 파서에서 거부됨 | `exports_ntfs_vdi_fixture_when_requested`로 fixture를 격리 경로에 재생성하고 표준/합성 VDI 모두 파일 목록·17개 복사·손상 항목 사유를 최신 release에서 확인; 캡처 `continuation-vde019-standard-release-031918.png`, `continuation-vde019-synthetic-refreshed-032017.png`; 세션 정리 후 process/session 0 | 오류 억제 버튼 클릭·외부 키보드·독립 Visual Reviewer는 포그라운드 안전 차단 또는 별도 검토가 필요 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md`·`docs/MASTER_PLAN.md` | VDE-016·019 외부 키보드 검증 경계 정리 | 실제 VDI 행을 대상으로 한 하네스 키 입력 경로와 선택 상태 증거가 분리되어 있지 않음 | `Key Ctrl+A`와 `-SelectAllVdi`를 하네스에 추가하고 실제 표준 VDI에서 선택 전 `0개`, 시드 선택 후 `16개` 캡처를 확인; 포그라운드가 대상 창이 아니어서 안전 차단된 `Key Ctrl+A` 시도와 세션 `PROCESS_COUNT=0`·`SESSION_COUNT=0`·임시 루트 삭제를 기록 | 외부 키보드 E2E·독립 Visual Reviewer는 미검증; PowerShell 구문 분석 통과 |
| 2026-09-22 | `app/src/app/tests/virtual_disk.rs`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-012 오류 억제 버튼 dispatch 검증 보강 | 기존 테스트가 억제 상태 메서드를 직접 호출해 실제 GPUI 버튼 이벤트 경로를 확인하지 못함 | 요약 카드 버튼을 `simulate_click`로 눌러 억제와 재표시를 모두 확인하고, 버튼이 화면 밖으로 밀리지 않도록 1200×1000 테스트 창으로 검증; 전체 155 passed·4 ignored, `cargo check --locked`, Clippy exit 0(기존 경고 7건) | 실제 릴리스 앱 버튼 조작과 독립 Visual Reviewer는 VDE-012 후속 |
| 2026-09-22 | `app/src/main.rs`·`app/src/window/service_view.rs`·`app/src/platform/windows/tray.rs`·`app/src/virtual_disk/vdi.rs` | Clippy baseline 정리 | 기존 표준 Clippy 경고 7건이 품질 게이트에 남아 있음 | 모듈 문서 주석·불필요한 mutable FFI 참조·수동 나머지 검사·중복 클로저를 정리하고 표준 Clippy 경고 0건, 전체 155 passed·4 ignored, `cargo check --locked` 확인 | 전체 rustfmt check의 기존 baseline 포맷 차이는 별도 정리 범위 |
| 2026-09-22 | `scripts/Verify-Workspace.ps1`·`docs/VERIFICATION.md`·`docs/MASTER_PLAN.md` | IDE 안전 통합 검증 재실행 | 코드·필수 GPUI 테스트·전체 테스트 결과를 한 번에 확인한 최신 증거가 문서에 연결되지 않음 | 필수 GPUI 테스트 25개와 전체 테스트 155 passed·4 ignored를 재실행하고 `IDE_VERIFIED` 출력 확인 | 데스크톱 표면은 `DESKTOP_PENDING`; 포그라운드 조건 확보 후 별도 하네스 실행 |
| 2026-09-22 | `scripts/Assert-ProjectDocs.ps1`·`scripts/Verify-Workspace.ps1` | 활성 TODO·검증 매트릭스 자동 정합성 게이트 | 새 작업 ID가 TODO에만 추가되거나 검증 매트릭스에 중복으로 기록될 수 있음 | 중첩 항목을 포함한 활성 ID 27개와 매트릭스 ID 27개의 중복·누락·고아 항목을 자동 검사하고 `Verify-Workspace.ps1` 첫 단계에 연결 | `DOCS_VERIFIED active=27 matrix=27`; 향후 작업 ID 변경은 코드 테스트 전에 즉시 실패 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-016·019 포그라운드 입력 한계 재검증 | 기본 `SetForegroundWindow` 경로만으로는 실제 VDI 목록에 외부 키를 보낼 수 없음 | UI Automation `SetFocus`와 `SetWindowPos` 최상위 전환을 추가 시도했지만 현재 데스크톱 포그라운드가 유지됨; 하네스 안전 차단으로 입력 누출을 방지하고 세션 종료 후 프로세스·세션 0과 임시 루트 삭제 확인 | 외부 키보드 E2E와 독립 Visual Reviewer는 미검증; 별도 사용자 포커스/검증 표면이 필요 |
| 2026-09-22 | `docs/TODO.md`·`docs/VERIFICATION.md`·`docs/MASTER_PLAN.md` | VDE-013 완료 승격 | 실제 VDI 성공 경로 증거가 VDE-019에 추가되었지만 VDE-013 완료 기록과 활성 대기열이 남아 있었음 | VDI 경로·MBR/NTFS 파티션·게스트 루트 연결 캡처와 GPUI 새로고침 테스트를 근거로 VDE-013을 완료 이력으로 이동; 활성 ID·검증 매트릭스 `26/26`, 전체 테스트 기준 157 passed·4 ignored | 폴더 진입·범위 선택·외부 키보드 등은 VDE-014~016의 잔여 범위 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-014 실제 목록 재검증 | 기존 캡처 이후 최신 release에서 실제 표준 VDI 목록 상태를 다시 확인할 증거가 필요함 | 1200×1000 격리 release에서 `$Extend`·`many_subdirs` 폴더와 숨김/시스템 파일 행을 캡처; 폴더 진입 Click은 포그라운드 안전 차단으로 입력을 보내지 않았고 정리 후 process/session 0 | 실제 폴더 진입·범위 선택·외부 키보드는 미검증 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-015 표준 VDI 자동 복사 재검증 | 기존 복사 E2E 증거 이후 최신 release에서 숨김/시스템 포함 대상 파일과 실패 요약을 다시 대조할 필요가 있음 | 1200×1000 격리 release 자동 복사 캡처 `vde015-continuation-autocopy-1850-035033.png`; 대상 `-Force` 재검사에서 17개·937,234바이트와 손상 `many_subdirs` 실패 사유 일치; 세션·대상 정리 후 process/session 0 | 대용량 폴더 중지 세분화는 후속 |
| 2026-09-22 | `app/src/virtual_disk/vdi.rs`·`app/src/virtual_disk/vdi/fixtures.rs` | VDI 테스트 fixture 책임 분리 | VDI 리더 본문에 합성 VDI·raw fixture 생성과 임시 파일 정리 코드가 함께 있어 966줄까지 증가함 | 테스트 전용 `vdi/fixtures.rs`로 fixture/export helper를 이동하고 `vdi.rs`를 821줄로 축소; `virtual_disk::vdi` 14개 테스트·전체 157 passed·4 ignored·locked check·Clippy `-D warnings`·`Verify-Workspace.ps1` 통과, 최대 파일 834줄·54개 파일·20,894줄로 지도 갱신 | 동작 변경 없는 구조 리팩터링; 전체 rustfmt check는 기존 baseline 포맷 불일치로 별도 정리 범위 |
| 2026-09-22 | `scripts/Assert-ProjectDocs.ps1`·`docs/TODO.md`·`docs/DEVELOPMENT_GUIDE.md` | 판단·환경 보류 항목 정합성 게이트 | TODO에 보류 항목 절은 있었지만 검증 스크립트가 활성 TODO·검증 매트릭스만 검사함 | `decision-task-ids` 메타데이터를 추가하고 활성 ID 존재·중복·형식·고아 ID를 자동 검사; 구현·환경 선택이 필요한 작업을 별도 기록한 상태와 검증 경계를 같은 게이트에서 확인 | 제품 판단이 필요한 항목의 완료 여부를 자동 결정하지 않으며, 사용자가 선택해야 하는 범위는 계속 TODO에 남김 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md`·`docs/MASTER_PLAN.md` | VDE-019 최신 release 화면 재검증 | 기존 표준 VDI 캡처 이후 최신 release에서 숨김/시스템 목록과 자동 복사 요약을 다시 확인할 최신 증거가 필요함 | VirtualBox 7.2.14 표준 VDI를 1200×1000 격리 release 앱에 주입하고 `continuation-vde019-current-release-040648.png`에서 숨김·시스템 행, 17개·915.3KB·실패 1건과 `many_subdirs` 손상 사유 확인; 세션 종료 후 process/session 0 | 구현 담당자 화면 확인만 추가했으며 독립 Visual Reviewer·외부 키보드·오류 억제 버튼 조작은 완료로 승격하지 않음 |
| 2026-09-22 | `scripts/Assert-ProjectStructure.ps1`·`scripts/Verify-Workspace.ps1`·`docs/DEVELOPMENT_GUIDE.md` | 1,000줄 구조 트리거 자동 게이트 | PROJECT_MAP의 수동 측정값과 실제 소스가 어긋나거나 1,000줄 초과가 다음 작업까지 숨겨질 수 있음 | `app/src/**/*.rs` 파일 수·전체 줄 수·최대 파일·800~1,000줄 경고 수를 PROJECT_MAP과 대조하고, 1,000줄 이상을 실패 처리; `Verify-Workspace.ps1` 선행 단계에 연결 | 구조 리팩터링 자체를 자동 수행하지 않으며, 위반 시 해당 작업에서 책임 분할을 먼저 수행해야 함 |
| 2026-09-22 | `app/src/app/mod.rs`·`app/src/app/validation.rs`·`app/src/app/virtual_disk_ops.rs`·`app/src/app/tests/virtual_disk.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1` | VDE-014 하위 폴더 진입 재현과 stale 목록 제거 | 포그라운드 Click이 안전 차단되어 실제 손상 하위 폴더 화면을 재현하기 어려웠고, 열거 실패 시 이전 목록이 남을 수 있었음 | 검증 전용 `-InitialGuestPath`와 `GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_GUEST_PATH`를 추가하고, 시드 책임을 `validation.rs`로 분리했으며 디렉터리 열거 실패 시 행·선택 집합을 비운 뒤 오류를 표시; 전용 GPUI 테스트, 최종 표준 VDI release 캡처 `vde014-initial-guest-path-many-subdirs-final-042633.png`, 세션 정리 process/session 0 확인; 전체 158 passed·4 ignored | 실제 포그라운드 폴더 Click·외부 키보드는 여전히 미검증 |
| 2026-09-22 | `app/src/app/mod.rs`·`app/src/app/validation.rs`·`docs/PROJECT_MAP.md` | 검증 시드 책임 분리 | `AppRoot`에 검증 전용 초기 패널·VDI·게스트 경로 주입이 누적되어 800줄 경고를 넘김 | 검증 시드 함수를 `validation.rs`로 이동해 `mod.rs`를 748줄로 줄이고, 실제 측정값을 55개 파일·21,008줄로 갱신; cargo check 통과 | 동작 변경 없는 구조 분리이며 800줄 경고는 `copy.rs`·`vdi.rs`·`ntfs.rs` 3개로 유지 |
| 2026-09-22 | `app/src/virtual_disk/copy.rs`·`app/src/app/virtual_disk_copy.rs`·`app/src/virtual_disk/mod.rs` | VDE-015 대용량 복사 중지 세분화 | 중지 플래그가 선택 항목 사이에서만 확인되어 큰 파일·하위 폴더 복사 중 중지 요청이 지연됨 | 청크 전후 취소 확인, 취소된 부분 파일 제거와 제거 실패의 I/O 사유, 디렉터리 재귀·형제 항목 즉시 중단, `cancellation_stops_between_chunks_and_removes_partial_file` 회귀 테스트 추가; 최신 측정값 55개 파일·21,162줄 | `cargo check --locked`, Clippy `-D warnings`, 전체 테스트 결과와 문서 게이트는 `VERIFICATION.md`에 기록; `copy.rs`가 972줄 경고 구간에 진입했으므로 1,000줄 전 책임 분할 검토 |
| 2026-09-22 | `app/src/app/virtual_disk_ops.rs`·`app/src/window/virtual_disk.rs`·`app/src/app/validation.rs` | VDE-014 Shift 범위 선택 보강 | Shift 클릭이 Ctrl 클릭과 같은 단순 additive 토글로 처리되어 범위 선택이 동작하지 않음 | 목록 기준점(anchor)을 저장하고 순방향·역방향 Shift 범위 선택, Ctrl+Shift 범위 확장을 연결; `shift_range_selection_uses_anchor_in_both_directions` 테스트와 최신 release 1200×1000 캡처 `vde014-shift-range-release-final-045106.png` 추가 | 캡처에서는 16개 선택·숨김/시스템 행·카드 경계를 확인했지만 실제 화면 마우스 Shift 클릭은 포그라운드 안전 하네스 제약으로 별도 E2E 미검증 |
| 2026-09-22 | `app/src/virtual_disk/vdi.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-017 실제 미지원 파티션 릴리스 E2E | GPUI 상태 렌더와 단위 fixture만 있어 실제 release 앱에서 미지원 파티션 메시지를 확인하지 못함 | `exports_unsupported_partition_vdi_fixture_when_requested`로 MBR 타입 `0x83`·NTFS 시그니처 없는 VDI를 격리 생성하고, `reads_unsupported_partition_fixture_without_claiming_ntfs`로 NTFS 오인 방지를 확인; release 캡처 `vde017-unsupported-partition-release-fixed-033450.png`에서 오류 카드·파티션 경고 확인, 전체 157 passed·4 ignored·Clippy exit 0, process/session 0 | 실제 실행 중 VM E2E와 독립 Visual Reviewer는 후속 |
| 2026-09-22 | `app/src/sync_history.rs`·`app/src/app/background.rs`·`app/src/main.rs` | D-018 동기화 실행 이력 저장 | 실행 결과가 화면 로그와 설정 상태에만 남아 앱 재시작 후 이력을 조회할 파일이 없음 | `sync-history.json`에 실행 순서·작업 식별자·시각·결과 건수·중지·요약을 append하고 손상 JSON은 덮어쓰지 않음, 전용 2개 테스트와 전체 143 passed·4 ignored·Clippy 기존 경고 7건, 52개 파일·19,884줄 기준 지도 갱신 | 이력 보존 정책은 로그와 동일하게 D-019에서, UI 목록은 D-020에서 후속; commit `97009c3` push 완료 |
| 2026-09-22 | `app/src/sync_history.rs` | D-019 동기화 이력 보존 정책 | JSON 이력은 추가만 되어 오래된 실행 결과가 무한히 남을 수 있음 | `LogConfig.max_age_days`·`max_files`로 기간·개수 초과분을 새 append 전에 제거하고 최소 한 건을 유지, 보존 경계 테스트·전체 144 passed·4 ignored·Clippy 기존 경고 7건, 52개 파일·19,946줄 기준 지도 갱신 | 파일 용량 롤링은 JSON 이력에 적용하지 않으며 최근 이력 화면은 D-020 후속; commit `ed71af4` push 완료 |
| 2026-09-22 | `app/src/sync_history.rs`·`app/src/app/mod.rs`·`app/src/app/events.rs`·`app/src/window/file_sync.rs`·`app/src/app/tests/file_sync.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1` | D-020 최근 동기화 이력 카드 부분 구현 | 저장된 실행 결과를 앱 재시작 후 패널에서 볼 수 없고 완료 직후 목록 갱신도 없음 | 최신 20건 로드·완료 이벤트 새로고침·상태/결과 건수/소요 시간 카드·폭 회귀 테스트와 GPUI 시드 렌더 테스트, `-SeedHistory`·`-InitialPanel FileSync` 검증 경로 추가, 전체 145 passed·4 ignored·Clippy 기존 경고 7건, 52개 파일·20,101줄 기준 지도 갱신 | 격리 release 시드 패널 캡처 `d020-history-panel-012458.png`에서 중지/실패/성공 3행 확인, processCount=0·sessionCount=0; 독립 Visual Reviewer는 후속; commits `031148e`, `ff9dc72` push 완료 |
| 2026-09-22 | `app/src/virtual_disk/copy.rs`·`app/src/virtual_disk/copy/tests.rs`·`docs/PROJECT_MAP.md` | 1,000줄 트리거 복사 테스트 책임 분리 | 복사 중지 보강으로 테스트가 운영 복사 엔진 본문에 누적되어 `copy.rs`가 1,002줄에 도달함 | 테스트 326줄을 `copy/tests.rs`로 이동하고 운영 본문을 673줄로 축소; 전체 56개 파일·21,258줄, 최대 821줄·경고 2개로 갱신; 복사 엔진 테스트 10개 통과 | 동작 변경 없는 구조 분리이며 부분 파일 정리 기능은 별도 후속 커밋에서 검증한다 |
| 2026-09-22 | `app/src/virtual_disk/copy.rs`·`app/src/virtual_disk/copy/tests.rs`·`docs/TODO.md`·`docs/VERIFICATION.md`·`docs/MASTER_PLAN.md` | VDE-012·VDE-015 복사 실패 부분 결과 정리 | 원본 읽기·대상 쓰기·flush 실패가 새로 생성한 부분 대상 파일을 남길 수 있었음 | 실패 직전 출력 핸들을 닫고 부분 파일을 정리하되 원본 오류 사유를 보존; `collecting_copy_errors_removes_partial_output_and_keeps_issue`와 형제 파일 계속 처리 테스트, 최신 56개 파일·21,289줄 측정 반영 | 실제 대용량 VDI 중지 E2E와 독립 릴리스 UI 검토는 기존 잔여 조건 |
| 2026-09-22 | `app/src/virtual_disk/partition.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md`·`docs/MASTER_PLAN.md` | VDE-019 보호 MBR 및 대용량 외부 VDI 검증 보강 | 실제 VirtualBox GPT 보호 MBR이 `0xffff_ffff` 섹터 수를 사용해 일반 MBR 범위 검사에서 거부되었고, 80GB급 VDI를 검증 세션으로 복사할 수 없음 | 보호 MBR은 시작 LBA만 검증하고 회귀 fixture를 실제 값으로 보정; `-ExternalVdiPath`로 원본을 복사하지 않는 read-only 연결을 추가해 종료된 TACS VDI에서 GPT·NTFS 3.1·게스트 루트 시스템 폴더를 확인; partition 7개·VDI 14개 테스트, locked check·Clippy·release build 통과; 최신 측정값 56개 파일·21,295줄 | 실제 대용량 파일 중지·외부 키보드·실제 릴리스 오류 억제 버튼·독립 Visual Reviewer는 후속 |
| 2026-09-22 | `app/src/app/validation.rs`·`app/src/app/virtual_disk_copy.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-015 실제 VDI 중지 경계 보조 검증 | 실제 TACS VDI는 기본 루트 복사가 19개·4.1MB로 빨리 끝나 대용량 청크 중지를 재현하지 못했고 외부 키 입력은 포그라운드 안전 차단 상태임 | 검증 전용 `-CancelAfterMs`가 release 복사 시작 후 앱 중지 메서드를 호출하도록 추가; 실제 종료 TACS VDI 200ms 실행에서 `중지됨 · 파일 0개`와 캡처 `vde015-external-tacs-cancel-1200x1000-054536.png`를 확인; virtual-disk 72 passed·2 ignored, release build·원본 불변·VM poweroff·process/session 0 확인 | 실제 대용량 파일 청크 중지·외부 키보드·독립 Visual Reviewer는 완료로 승격하지 않음 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | D-020·G-001 2차 자체 시각 교차 확인 | 구현 세션의 기존 캡처만으로는 최신 release의 리사이즈 후 카드 경계를 다시 확인할 수 없음 | 별도 격리 세션에서 D-020을 994×702·1280×900으로, G-001을 994×702·1280×900으로 재캡처; 이력 3행·자동 시작 카드·안내 문장 폭을 확인하고 세션 종료 후 process/session 0 기록 | 같은 에이전트의 자체 교차 확인이며 독립 Visual Reviewer 검토는 여전히 후속 |
| 2026-09-22 | `app/src/app/validation.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-015·VDE-019 다중 파티션 실제 VDI 중지 재검증 | TACS VDI의 기본 선택 파티션은 작은 시스템 파티션이어서 OS 경로를 재현할 수 없었고, 파티션 선택 입력은 포그라운드 안전 차단으로 보낼 수 없음 | 검증 전용 `-VdiPartitionNumber`와 `GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PARTITION_NUMBER`를 추가하고, 실제 종료 TACS 파티션 5 선택 캡처 `vde015-tacs-partition5-root-060904.png`를 확인; 파티션 1 `$Extend`에서 250ms 중지 `vde015-tacs-extend-cancel-061128.png`는 파일 0개 중지, 600ms `vde015-tacs-extend-cancel-600-061151.png`는 8개·4.1MB 완료로 확인; 원본 길이 85,269,151,744바이트 불변·VM poweroff·process/session 0 | 실제 대용량 파일 청크 중지·외부 키보드·독립 Visual Reviewer는 여전히 미검증 |
| 2026-09-22 | `app/src/sync/tests.rs`·`app/src/virtual_disk/vdi.rs`·`docs/TODO.md`·`docs/VERIFICATION.md`·`docs/MASTER_PLAN.md` | D-006 사전 순회 비용 측정·결정 | 전체 수 진행률을 위해 원본을 두 번 열거할지 비용 근거가 없음 | 3,000개 파일 3회 측정에서 사전 순회 `0.003초`, 실제 동기화 `3.262~3.308초`, 추가 비용 약 `0.1%`; 종료 TACS `TACS.vdi` NTFS 파티션 1은 파일 19개·폴더 9개, 트리 1회 `0.524초`·2회 `0.127초`; 정확한 진행률을 위해 사전 순회 채택, D-007·D-008 구현으로 이관 | 신규 파일 복사 기준 측정이며 대규모 무변경 폴더 비용은 D-007·D-008 구현 후 별도 회귀 측정 |
| 2026-09-22 | `app/src/sync/mod.rs`·`app/src/app/background.rs`·`app/src/app/state.rs`·`app/src/app/events.rs`·`app/src/app/tests/file_sync.rs`·`docs/TODO.md`·`docs/VERIFICATION.md`·`docs/MASTER_PLAN.md` | D-007·D-008 사전 총량·진행률 바 | D-006에서 채택한 사전 순회 결과가 UI 이벤트와 진행률 표시까지 연결되지 않음 | 정책 일치 사전 순회·`SyncProgress.total`·백그라운드 이벤트·진행률 계산·하단 고정 Progress 바를 구현하고, 사전 수/실제 보고 단위 및 compact 상태 표시줄 bounds를 GPUI 회귀 테스트로 고정; 전체 173 passed·5 ignored·Clippy `-D warnings`·필수 GPUI 31개; 실제 release 캡처 `d008-progress-running-1000x700-205653.png` | 사전 순회 권한 오류 시 진행률을 숨기는 보수적 경계; 독립 Visual Reviewer는 후속 |
| 2026-09-22 | `app/src/app/tests/virtual_disk.rs`·`scripts/Verify-Workspace.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-014 폴더 더블클릭 GPUI 이벤트 검증 | 기존 폴더 진입 테스트가 상태 메서드 직접 호출에 머물러 실제 행 `on_click`의 더블클릭 분기를 고정하지 못함 | `virtual_disk_directory_row_double_click_enters_directory_and_refreshes_entries`가 렌더된 폴더 행에 `MouseDown/MouseUp click_count=2`를 전달해 경로 이동·새로고침·오류 시 목록 제거를 확인; 필수 GPUI 테스트 26개·전체 161 passed·4 ignored·check·Clippy·구조/문서 게이트 통과; 최신 구조 56개 파일·21,371줄·최대 821줄 | 실제 데스크톱 Click·Shift 입력과 독립 Visual Reviewer는 포그라운드 안전 경계로 미검증 |
| 2026-09-22 | `app/src/app/virtual_disk_copy.rs`·`app/src/app/validation.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-015 실제 대용량 청크 취소 보조 검증 | 실제 TACS VDI에서 자연 속도 복사가 빨리 끝나 대용량 파일 중간 취소를 일정하게 재현하기 어려움 | 검증 전용 `-ReadDelayMs`를 추가해 일반 실행에는 지연을 주지 않고 게스트 `read_at` 호출만 늦춤; 종료된 TACS의 `$Extend/$RmMetadata/$TxfLog`에서 실제 2MiB 파일 복사 중 0바이트 부분 파일을 관찰하고 `-CancelAfterMs 2200` 후 미완성 파일 제거·완료 파일 보존, UI `중지됨 · 파일 2개 · 64.0 KB`와 캡처 `vde015-txf-log-slow-chunk-before-cancel-062617.png`, `vde015-txf-log-slow-chunk-after-cancel-062619.png` 확인; 원본 85,269,151,744바이트·VM poweroff·process/session 0 | 자연 속도 대용량 청크 중지·독립 Visual Reviewer·실제 릴리스 버튼 조작은 후속 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/DEVELOPMENT_GUIDE.md`·`docs/VERIFICATION.md`·`docs/TODO.md` | G-003 실제 divider 드래그 검증 경로 보강 | 기존 `CLAUDE_LOCAL` 하네스가 Click·Wheel만 지원해 스플리터 mouse-up 저장 콜백을 실제 창에서 시도할 수 없음 | 포그라운드 안전 검사를 유지한 `-Action Drag -X -Y -ToX -ToY`와 단계별 상대 마우스 이동을 추가하고, 개발·검증 문서와 G-003 작업 상태를 갱신; PowerShell 구문 분석 및 기존 GPUI 드래그 회귀 테스트로 검증 | 실제 데스크톱 포그라운드 확보와 독립 Visual Reviewer는 후속 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/PROJECT_MAP.md` | G-003 드래그 실패 정리 경계 보강 | 드래그 중 상대 마우스 이동이 실패하면 전역 마우스 왼쪽 버튼이 눌린 채 남을 수 있음 | `Drag` 예외 경로에서 `LEFTUP`을 보장하고 스크립트 구문·구조 게이트를 재검증; 대상 창 포그라운드 실패 시에는 입력을 보내지 않는 기존 안전 경계 유지 | 실제 데스크톱 입력과 독립 Visual Reviewer는 여전히 환경 의존 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/PROJECT_MAP.md` | Click·Ctrl+A 입력 실패 정리 경계 보강 | 좌클릭 해제 또는 Ctrl 키 해제가 실패하면 전역 입력 상태가 남을 수 있음 | `Click`의 `LEFTUP`, `Ctrl+A`의 Ctrl 해제를 예외 경로에서 보장하고 구문·문서·전체 검증 게이트를 재실행; 기존 포그라운드 안전 차단 유지 | 실제 데스크톱 입력과 독립 Visual Reviewer는 여전히 환경 의존 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | G-003 최신 release 드래그 재시도 | 현재 release의 divider 위치와 입력 경계를 다시 확인할 필요가 있음 | 1000×700 격리 release를 실행해 `next-g003-before-065645.png`를 캡처; `Drag`는 현재 포그라운드 `66246`으로 안전 차단되어 전역 입력을 보내지 않았고 세션 종료 후 프로세스·임시 루트 0개 | 실제 mouse-up 저장과 독립 Visual Reviewer는 포그라운드 환경 의존으로 미검증 |
| 2026-09-22 | `VBoxManage.exe`·`docs/TODO.md`·`docs/VERIFICATION.md` | VDE-017·VDE-021 실행 중 VM 환경 점검 | 실행 중 VM 가드와 Guest Control E2E를 수행할 실제 실행 VM·Guest Additions·자격 증명 경계가 필요함 | `VBoxManage list runningvms`가 비어 있음을 확인하고 TACS `showvminfo --machinereadable`에서 `VMState=poweroff`를 확인; VM 시작·변경 없이 현재 환경의 실행 중 VM/Guest Control 검증 불가 근거를 기록 | 격리 테스트 VM·Guest Additions·자격 증명 주입 정책 확보 전에는 실행 중 VM 기능을 구현하거나 VM을 시작하지 않음 |
| 2026-09-22 | `docs/TODO.md`·`docs/PROJECT_MAP.md` | E-001~E-004 판단 보류 범위 명시 | 클립보드·프로세스 종료·전역 단축키·화면 캡처는 개인정보·권한·전역 동작 계약 없이 구현하면 사용자 범위를 넘을 수 있음 | 각 신규 기능의 사전 결정 항목을 TODO 판단 목록에 추가하고, 결정 전 백그라운드 수집·강제 종료를 구현하지 않도록 명시 | 사용자 제품 정책과 권한 범위 확정 전에는 기능 구현을 시작하지 않음 |
| 2026-09-22 | `app/build.rs`·`app/resources.rc`·`app/*.exe.manifest`·`docs/TODO.md`·`docs/VERIFICATION.md` | G-004 UAC 매니페스트 정리 완료 | `build.rs`는 `/MANIFEST:NO`만 지정하고 세 파일을 참조하지 않음 | 죽은 `resources.rc`와 두 UAC 매니페스트를 삭제하고, 자동 승격 없이 사용자가 관리자 권한으로 직접 실행하는 정책을 `docs/README.md`에 명시 | 권한 정책을 바꾸려면 gpui 매니페스트 충돌·배포 검증을 별도 작업으로 선행 |
| 2026-09-22 | `app/src/sync/tests.rs`·`docs/TODO.md`·`docs/VERIFICATION.md` | D-006 대량 파일 비용 측정 | 정확한 진행률 사전 스캔은 복사 순회를 한 번 더 수행하므로 비용 근거가 필요함 | 무시된 3,000개 파일 성능 테스트를 실제 임시 폴더에서 실행해 1회 복사 3.633초·826 files/sec 확인; 사전 스캔 비용은 아직 별도 측정하지 않아 사용자 판단 항목으로 유지 | 사전 스캔 도입 여부와 허용 가능한 대용량 지연은 제품 결정 후 D-007·D-008로 진행 |
| 2026-09-22 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/TODO.md`·`docs/VERIFICATION.md` | D-020 최신 release 자체 시각 검증 | 기존 시드 캡처만으로 현재 release의 좁은 폭·넓은 폭 이력 카드 상태를 다시 확인할 필요가 있음 | `-SeedHistory -InitialPanel FileSync`로 994×702·1280×900을 순차 실행·캡처; 1280×900에서 중지·실패 포함·성공 3행과 건수·소요 시간 표시를 확인하고 `next-d020-history-065416.png`·`next-d020-history-1280-065430.png`를 남김, 세션 종료 후 프로세스와 임시 루트 0개 | 같은 구현 세션의 자체 시각 검증이며 독립 Visual Reviewer 확인은 후속 |
| 2026-09-22 | `app/src/config.rs`·`app/src/app/mod.rs`·`app/src/app/ops.rs`·`app/src/app/validation.rs`·`app/src/app/virtual_disk_ops.rs`·`app/src/window/settings.rs`·`scripts/Invoke-ClaudeVisualCheck.ps1` | C-001 실행파일 옆 사용자 설정파일 | AppData의 `config.json`은 사용자가 찾기 어렵고 VDI 마지막 입력값은 재시작 후 사라짐 | 실행파일 옆 `settings.json` 우선 로드·저장, 구버전 AppData fallback, 격리 환경 override, `VirtualDiskConfig` 입력값 복원, 설정 저장·파일 위치 열기 버튼, 창 닫기·Drop 저장과 회귀 테스트 추가; 전체 167 passed·4 ignored·Clippy `-D warnings` 통과; release 설정 화면 1000×700 캡처 `target/visual-validation/captures/c001-settings-1000x700-111818.png`와 920×700 캡처 `target/visual-validation/captures/c001-settings-920x700-111840.png` 확인; 구조 56개 파일·22,003줄·최대 920줄 | — |
| 2026-09-22 | `app/src/app/virtual_disk_ops.rs`·`app/src/window/virtual_disk.rs`·`app/src/app/tests/virtual_disk.rs`·`scripts/Verify-Workspace.ps1` | VDE-024 지연 로딩 폴더 트리와 컴팩트 탐색 영역 | 단일 파일 목록만 있어 깊은 폴더를 열 때 반복 클릭이 필요하고, 큰 행·카드가 페이지 스크롤을 빠르게 늘림 | `GuestDirectoryTreeNode` 기반 폴더 트리, 좌우 `balanced_split`, 내부 트리·목록 스크롤, 행·열·카드 크기 축소와 GPUI 중첩 경로·카드 경계 테스트를 추가; 전체 169 passed·4 ignored·Clippy `-D warnings`; release 920×700·1000×700·1280×900 캡처를 남겼고 실제 트리 Click은 좌표 변환으로 확정하지 않아 GPUI 이벤트 테스트 근거로 분리; commit `4af7cc6` push 완료; 현재 구조 56개 파일·22,488줄·최대 920줄 | — |
| 2026-09-22 | `app/src/config_layout.rs`·`app/src/window/mod.rs`·`app/src/window/virtual_disk.rs`·`app/src/app/ops.rs`·`app/src/app/tests/virtual_disk.rs`·`.github/skills/gpui-visual-check/SKILL.md` | VDE-025 컬럼 폭 우선 배치와 레이아웃 영속화 | 스플리터가 폴더 트리를 과도하게 넓히고 파일명·속성·크기 열의 고정 폭이 읽기 영역을 압박하며, 사용자 조정값이 재시작 후 사라질 수 있음 | 트리 150~240px 제한·초기 폭 180px, 파일명 남은 폭 우선, 보조 열 최소 폭·조절 버튼·기본값 복원, `settings.json` 저장/복원·구버전 기본값, 리스트/그리드 컬럼 폭 규칙을 공통 지침과 시각 검증 스킬에 추가; 전체 172 passed·4 ignored·Clippy `-D warnings`, release 920×700·1000×700·1280×900 캡처; commit `195a43e` push 완료; 현재 구조 57개 파일·23,022줄·최대 946줄 | — |
| 2026-09-28 | `app/src/sync/{mod,patterns,links,browse,link_tests}.rs`·`app/src/window/file_sync/{browse,history}.rs`·`app/src/app/tests/file_sync_{browse,history}.rs` | D-014~016 링크 정책·제외 선택, D-020 이력 증거 보강 | 링크 모드가 스키마만 있고 실제 실행되지 않으며 숨김 항목 제외 선택과 이력 문구 검증이 부족함 | 원본 내부 Follow·상대 링크 Recreate·정션 변환·대상 충돌 비덮어쓰기·권한 오류 설명, 숨김/시스템 탐색과 제외 버튼, 이력 3행 문구/폭 테스트로 분리; 전체 186 passed·5 ignored·Clippy `-D warnings`, 65파일·24,411줄·최대 945줄 | D-020 독립 Visual Reviewer 재확인과 현재 릴리스 화면 캡처는 검증 기록 참조 |
| 2026-09-28 | `app/src/app/tests/file_sync_history.rs`·`docs/{TODO,MASTER_PLAN,VERIFICATION,PROJECT_MAP}.md` | D-020 독립 시각 검증 완료 | 최소 높이에서 마지막 이력 행의 뷰포트 진입 GPUI 단언이 없어 독립 검토 `FAIL` | 920×480 overflow·wheel offset·마지막 행 bounds 단언을 추가하고 전체 186 passed·5 ignored·Clippy `-D warnings` 확인; 독립 검토자가 격리 release 920×480·994×480·1280×480에서 스크롤바 드래그와 이력 행·건수·소요 시간·경계를 자체 캡처하고 새 단언 재실행 후 `PASS` 판정 | 현재 65파일·24,424줄·최대 945줄; 실제 wheel 입력 무반응은 성공으로 주장하지 않음 |
| 2026-09-29 | `scripts/Invoke-ClaudeVisualCheck.ps1`·`docs/DEVELOPMENT_GUIDE.md`·`.github/skills/gpui-visual-check/SKILL.md` | E2E 입력 후 사용자 작업 위치 복원 | 입력 직후 커서만 무조건 원위치로 옮기고 검증 앱 포커스는 남아 사용자 작업을 방해할 수 있음 | 입력 전 상태 저장·`finally` 복원, 현재 포커스·커서가 바뀌었으면 최신 사용자 조작을 덮어쓰지 않음, 격리 release 비파괴 클릭의 커서/포커스 복원 확인 | 캡처는 포커스 전환 없음; 실제 wheel 중 커서 변경은 복원을 건너뛰어 보고하고 전역 입력의 짧은 점유 자체는 남음 |
| 2026-07-29 | 편의 기능 스플리터 3곳 | 공용 레이아웃 승격 | 패널별 고정 초기 폭 | `window::balanced_split` | 설정 pane 과도 축소 방지, 양쪽 가용폭 사용 |
| 2026-07-29 | `app.rs` | 책임 단위 분할 + 재배치 | 1,798 | `app/` 7파일 (최대 564) | 대시보드·로그 렌더는 소유가 잘못돼 있어 `window/`로 이동 |
| 2026-07-29 | `platform/windows.rs` | 책임 단위 분할 + 승격 | 1,361 | `platform/windows/` 6파일 (최대 344) | `wide_null`을 `windows/mod.rs`로 **공용 승격** |
| 2026-07-29 | 배지·액션 버튼 | **중복 제거 (공용 승격)** | 4파일 합 2,121 | 4파일 합 1,981 + `ui.rs` 194 | 정의 4개 + 인라인 8곳 → `ui.rs` 하나로 |
| 2026-07-29 | 테마·스위치·스크롤 | 공용 정책 승격 + 레이아웃 교정 | 35/36 테마에 스위치 토큰 없음 | 런타임 대비 보정 + 공용 스위치 + 36종 감사 | 파일 동기화 컨텐츠의 고정 높이를 제거해 자동 스크롤 복구 |
| 2026-07-30 | 앱 셸·파일 동기화 | 조작 흐름 재설계 | 고정 사이드바 + 파일 동기화 이중 pane | 리사이즈 사이드바 + 전체 너비 단일 스크롤 | 실행 시 현재 입력 자동 저장·완료 이벤트 UI wake 포함 |
| 2026-07-30 | 통계 타일·설정 행·프리셋 칩 | **중복 제거 (공용 승격)** | 4파일 합 1,933 | 4파일 합 1,721 + `ui.rs` 207→300 | 정의 2개 + 인라인 복제 다수 → `ui::stat_tile`·`option_row`·`choice_chip` |
| 2026-07-30 | `sync.rs` | 책임 단위 분할 | 831 🟡 | `sync/` 2파일 (435 / 399) | 본문과 단위 테스트 분리 |
| 2026-07-30 | `app/tests.rs` | 책임 단위 분할 | 929 🟡 | `app/tests/` 4파일 (최대 448) | 픽스처는 `mod.rs`가 단독 소유, 시나리오별 하위 모듈 |
| 2026-07-30 | 주기 선택 UI | **기능 재설계 + 통일** | 패널별 고정 프리셋 칩 | `app/interval.rs` + `window/interval.rs` + `util.rs` | 드롭다운 + 사용자 정의 프리셋. 칩 패딩·주기 표기도 함께 통일(화면 변경 의도됨) |
| 2026-07-30 | 사이드바 전역 스위치 | 공용 승격 | 광고 차단 전용 인라인 | `AppRoot::render_sidebar_switch` | 파일 동기화 스위치를 같은 모양으로 추가하며 승격 |
| 2026-07-30 | 로그 레벨 칸 | **중복 제거 (공용 승격)** | `dashboard` 64px / `log_view` 72px | `ui::log_level_label` (76px) | 좁은 쪽에서 `SUCCESS`가 접혀 잘렸다. 레벨→색 매핑 중복도 함께 흡수 |
| 2026-07-30 | `scroll_pane` | 레이아웃 고정 | 세로만 스크롤, 가로 `visible` | `overflow_x_hidden` 추가 | 컨텐츠가 뷰포트 폭 대신 내용 폭으로 잡히는 경로 차단(가설 기반) |

앞의 두 작업은 **동작 변경 없이** 수행했다. 세 번째 작업은 아래 한 건을 제외하면 화면이 동일하다.

- `service_view`의 등록/지금 실행 버튼이 `sidebar_primary` → `primary` 토큰으로 바뀌었다.
  사이드바 토큰을 패널 버튼에 쓰던 것이 의미 매핑 규칙 위반이라 승격하면서 교정했다.

세 작업 모두 `cargo check`(경고 0) · `cargo test`(12 passed / 1 ignored)로 확인했다.

**줄 수 총합은 55줄 늘었다**(`ui.rs`의 문서 주석 때문). 대신 패널 4개가 140줄 줄었다.
공용 승격의 목적은 총량 감소가 아니라 **변경 지점을 하나로 만드는 것**이다.

### 2026-07-30 리팩터링 (🟡 경고 해소)

정본의 순서대로 **① 중복 제거 → ③ 책임 단위 분할**을 수행했다. ②(오배치 이동)는 대상이
없었다. ①만으로는 `sync.rs`·`app/tests.rs`가 임계값 아래로 내려가지 않아 ③까지 진행했다.

- 패널 4개 212줄 감소(`ad_block` −57, `settings` −54, `file_sync` −42, `dashboard` −14),
  `ui.rs`는 93줄 증가. 결과적으로 🟡 경고 **2건 → 0건**, 최대 파일 929 → 656줄
- **동작 변경 없음**: `cargo check` 경고 0, 34개 테스트 통과, 실제 앱 캡처로
  광고 차단·설정 패널이 승격 전과 동일하게 그려지는 것을 확인
- 분할로 테스트 경로가 `app::tests::<name>` → `app::tests::<모듈>::<name>`으로 바뀌어
  `Verify-Workspace.ps1`의 필수 테스트 매칭을 모듈 경로에 의존하지 않도록 함께 고쳤다

---

## 다음 리팩터링 후보

우선순위는 줄 수가 아니라 **구조 개선 효과** 순이다.

### 1순위 — 남은 중복 제거 (줄 수 무관, 지금 처리 가능)

**추적 중인 승격 후보 없음.** 새로 발견하면 「중복 헬퍼 추적」 표에 먼저 적는다.

다만 **`debug_selector` 래퍼**는 관찰 대상이다. `ui::action_button`(`Stateful<Div>`)과
`ui::toggle_switch`(`Switch`)가 debug_selector를 달지 않아, 테스트에서 클릭해야 하는 곳마다
`div().debug_selector(..)`로 감싸는 한 줄이 14곳에 복제돼 있다. 헬퍼 안으로 옮기려면 `id`를
`impl Into<ElementId>`에서 문자열로 좁혀야 하는데, `("svc-start", ix)`처럼 튜플 id를 쓰는
호출부 3곳이 걸린다. **한 줄짜리 관용구라 지금은 승격하지 않는다.** id 체계를 손볼 일이
생기면 함께 처리한다.

### 2순위 — 책임 재배치·분할 (중복 제거 후에도 크면)

**해소됨 — `config.rs`·`app/mod.rs` 경고 후보.** E-001에서 설정 회귀 테스트는
`config/tests.rs`로, 앱 생성·설정 복원·갱신 루프는 `app/startup.rs`로 옮겼다.
설정 모델과 앱 셸은 각각 원래 모듈에 남겨 책임을 분리했다. 현재 크기는 위 실측을 따르며,
이전 경고를 미완료 분할 작업으로 유지하지 않는다.

- **`app/virtual_disk_ops.rs`·`virtual_disk/vdi.rs`** — VDI 조작/상태와 read-only
  리더의 책임이 경고 구간이다. 다음 변경 전에 공통 안전 가드·조작·픽스처의 소유 책임을
  검토하고, 중복 제거와 책임 이동 후에도 크면 의미 단위로 나눈다.
- **`app/tests/file_sync.rs` (831)** — 최소 창 회귀 추가로 800줄 경고 구간에 들어갔다. 다음 감시·이력 시나리오가 추가되면
  레이아웃/조작/영속화로 다시 나눈다.
- **`window/service_mgr.rs` (694)** — 가상 리스트 행 렌더가 큰 비중을 차지한다.
  800줄에 닿으면 행 렌더를 `service_mgr/row.rs`로, 보기 설정을 `service_mgr/settings.rs`로 분리한다.
- **`window/file_sync.rs` (699)** — 진행률·최근 이력·감시 방식 설정 UI가 커질 때 책임 증가를 검토한다.
  작업 선택·설정·실패 기록의 렌더 책임을 의미별 하위 모듈로 나누는 것이 자연스럽다.
