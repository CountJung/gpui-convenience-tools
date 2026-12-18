---
name: gpui-visual-check
description: GPUI 레이아웃·시각 회귀를 조사하고 실제 화면으로 검증하는 실행 절차. UI를 바꿨거나, 사용자가 스크린샷으로 레이아웃 이상(폭이 안 맞음, 잘림, 스크롤 안 됨)을 보고했거나, 폭·높이·스크롤 회귀를 재현해야 할 때 사용한다. 창 캡처 하네스 운용, `debug_bounds` 진단 테스트, 재현 매트릭스, 정리 확인까지를 다룬다.
---

# GPUI 시각·레이아웃 검증 실행 절차

> **정책이 아니라 절차 문서다.** 어느 표면에서 무엇을 `PASS`로 판정하는지, 어떤 증거를
> 남기는지는 `docs/DEVELOPMENT_GUIDE.md`의 「실행 표면 하드 게이트」와
> 「GPUI 시각 검증 및 독립 크로스체크」가 정본이다. 여기에는 규칙을 다시 쓰지 않고
> **어떻게 하는가**만 적는다.

---

## 순서

1. 기존 관련 자동 테스트와 증거를 먼저 확인한다
2. 재현되면 → 고치고 회귀 테스트로 남긴다
3. 재현되지 않으면 → **재현 매트릭스**를 돌린다
4. 표시·OS 경계에 필요한 실제 화면 검증만 수행한다
5. 정리 확인 후 보고

화면부터 띄우지 않는다. 관련 창 너비의 기존 좌표·결과 테스트로 원인을 먼저 좁힌다.

---

## 1. 기존 테스트와 필요한 `debug_bounds` 진단

기존 bounds 테스트로 원인을 알 수 없으면 임시 `#[gpui::test]`로 좌표·크기를 찍는다.
이미 검증된 수용 기준에 같은 테스트를 새로 만들 필요는 없다.

```rust
#[gpui::test]
fn diag_widths(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (_view, cx) = cx.add_window_view(|_, _| test_app_root(ActivePanel::FileSync));

    for w in [920.0f32, 994.0, 1280.0, 1600.0] {
        cx.simulate_resize(size(px(w), px(700.0)));
        refresh(cx);
        let vp = cx.debug_bounds("file-sync-page").unwrap();
        let card = cx.debug_bounds("file-sync-job-list-card").unwrap();
        println!("win={w} vp={:?} card={:?}", vp.size.width, card.size.width);
    }
}
```

```powershell
cargo test -p gpui-convenience-tools diag_widths -- --nocapture
```

지켜야 할 것:

- **여러 창 너비를 돌린다.** 컨텐츠가 뷰포트보다 넓으면 어차피 뷰포트 폭으로 잘려 정상으로
  보인다. 최소 지원 폭만 확인하면 **컨텐츠가 뷰포트보다 좁아지는 넓은 창에서만 나타나는
  폭 회귀를 통째로 놓친다.**
- 끝나면 자신이 추가한 임시 진단만 패치로 제거한다. 파일 전체를 되돌려 사용자 변경을 없애지 않는다.
- 재현에 성공했다면 진단 테스트를 정식 회귀 테스트로 다듬어 남기고
  `scripts/Verify-Workspace.ps1`의 필수 테스트 목록에 이름을 추가한다.

### `debug_bounds`가 요소를 못 찾을 때

`ui::action_button`(`Stateful<Div>`)과 `ui::toggle_switch`(`Switch`)는 `debug_selector`를
달지 않는다. 테스트에서 클릭해야 하면 호출부에서 감싼다 — 저장소의 기존 관용구다.

```rust
div().debug_selector(|| "sync-apply-paths".to_string())
    .child(ui::action_button("sync-apply-paths", ...))
```

---

## 2. 재현 매트릭스 (사용자 보고를 재현하지 못할 때)

보고된 증상과 관련된 조건만 선택한다. 아래 모든 조건을 매 작업마다 반복하지 않는다.

| 조건 | 왜 보는가 |
| --- | --- |
| 신규 실행 | 기준선 |
| 리사이즈(좁게 ↔ 넓게) | 스플리터 상태가 창 크기 변화를 못 따라가는 경우 |
| 최소화 → 복원 | 크기 0 프레임에서 잡힌 레이아웃이 남는 경우 |
| 디버그 빌드 | `debug_assertions` 분기(inspector 등) 차이 |
| 스크롤 후 | 스크롤 오프셋이 붙은 상태의 재배치 |
| 백그라운드 작업 중 | 잦은 재렌더·이벤트 폭주 상태 |
| 트레이 숨김 → 복원 | 창이 숨겨진 동안의 레이아웃 |
| 사용자와 같은 창 크기 | 스크린샷의 창 크기를 그대로 맞춘다 |

선택한 조건에서 재현하지 못했으면 그 조건과 결과를 보고한다. 재현한 척하지 않는다.

### 스크린샷에서 역산하기

재현에 실패해도 스크린샷은 단서를 준다. 특히 **폭**은 역산이 잘 된다.

- 섹션마다 오른쪽 끝이 다르다 → 각 섹션이 **자기 내용 폭**으로 잡혔다는 뜻.
  각 섹션의 폭이 그 안의 가장 긴 요소(헤더 버튼 줄, 안내 문장)와 일치하는지 확인하면 확정된다.
- 형제 요소는 정상 폭인데 스크롤 안쪽만 좁다 → 스크롤 컨테이너가 자식에게 폭을 주지 못한 것.
- 글자가 잘리거나 두 줄로 접힌다 → 고정 폭(`w(px(..))`)이 라벨보다 작다.
  `min_w` + `whitespace_nowrap`으로 고치고, 같은 칸이 두 파일에 있으면 `ui.rs`로 승격한다.

### 리스트·그리드 컬럼 폭 점검

- 파일명·경로처럼 핵심 식별 정보에 남은 폭을 우선 배정하고, 종류·속성·크기 같은 보조
  컬럼은 읽을 수 있는 최소 폭을 먼저 확보한다. 보조 컬럼의 고정 폭 때문에 파일명 컬럼이
  지나치게 줄어들면 레이아웃 실패로 판정한다.
- 헤더와 행의 동일 컬럼이 같은 폭 계산을 사용하는지 `debug_bounds`로 확인한다. 고정 열은
  `min_w`·`flex_shrink_0`·`whitespace_nowrap`·`overflow_hidden`을 함께 검사하고, 핵심
  식별자 열에는 최소 폭이 있는지 확인한다.
- 스플리터나 컬럼 폭을 사용자가 조정할 수 있으면 드래그/조절 입력 전후 bounds와 상태를
  확인하고, 설정 저장 후 재시작했을 때 같은 폭이 복원되는지 설정 round-trip 테스트를
  추가한다. 폭 저장 없이 조절만 되는 UI는 완료로 기록하지 않는다.
- 기본·최소 폭을 확인하고 넓은 폭에서 발생한 결함일 때 그 폭도 추가한다.
  해당 조건을 다루는 기존 bounds 테스트·릴리즈 캡처는 재사용할 수 있다.

가설에 따라 구조적으로 막았다면 **"가설 기반"임을 결과 보고와 `docs/MASTER_PLAN.md`에 명시한다.**

---

## 3. 실제 화면 검증 — `CLAUDE_LOCAL` (Windows 로컬 하네스)

### 입력 전 표면·복원 지원 확인

공통 지침의 실행 표면 하드 게이트를 먼저 적용한다. 포인터·포커스 복원이 필요한데
현재 `DESKTOP` 공식 API가 저장·복원·사용자 개입 감지를 지원하지 않으면 입력하지 않는다.
PowerShell 하네스를 같은 Desktop 세션에 섞어 입력·포커스 복원을 우회하지 않는다.
비활성 `Capture`, `-InitialPanel`·설정 시드와 GPUI 이벤트 테스트를 우선 사용하고,
꼭 필요한 실제 OS 입력만 하네스 사용이 허용된 `CLAUDE_LOCAL` 환경에 인계한다.
아래 명령은 그 허용된 환경에서만 실행한다.

### 기본 흐름

```powershell
# 앱이 떠 있으면 exe가 잠겨 release 빌드가 실패한다. 항상 Stop → build 순서.
scripts\Invoke-ClaudeVisualCheck.ps1 -Action Stop
cargo build -p gpui-convenience-tools --release

scripts\Invoke-ClaudeVisualCheck.ps1 -Action Start -SeedConfig <config.json> -SeedHistory <sync-history.json> -InitialPanel FileSync -Width 994 -Height 702
scripts\Invoke-ClaudeVisualCheck.ps1 -Action Click -X 0.12 -Y 0.65
scripts\Invoke-ClaudeVisualCheck.ps1 -Action Capture -Name after-click
scripts\Invoke-ClaudeVisualCheck.ps1 -Action Stop
```

캡처된 PNG는 Read 도구로 직접 연다. 경로는 `Capture`가 JSON으로 돌려준다.

### 좌표 지정

`-X`/`-Y`는 **클라이언트 영역 기준 0~1 비율**이다. 캡처 이미지에서 요소 중심 픽셀을 읽고
캡처 크기로 나누면 몇 px 오차 안에서 맞는다(캡처는 창 전체 rect이므로 테두리만큼 어긋난다).

- **요소 중앙을 노린다.** 목록 항목 사이 간격에 떨어지면 아무 일도 일어나지 않는다.
- `Click`/`Wheel`은 실제 화면 좌표를 `at`으로 출력한다. 빗나갔을 때 이 값으로 보정한다.
- **눌렀다고 가정하지 말고 다시 캡처해 확인한다.** 특히 패널 전환처럼 무거운 동작
  (예: 서비스 목록 조회)은 기본 대기(700ms)보다 오래 걸릴 수 있어 재캡처가 필요하다.
- 캡처만 필요한 단계는 `Capture`를 우선한다. 입력 동작의 JSON `restore`에서 커서·포커스가
  `restored`인지 확인하고, `skipped-*`·`failed*`이면 실제 복원되지 않은 이유를 보고한다.
  `finally` 호출만으로 성공을 판정하지 않는다. 공통 지침대로 커서 또는 포커스 중 하나라도
  사용자 개입이 감지되면 입력을 중단하고 **둘 다 복원하지 않는지** 확인한다. 생략과 API
  미지원·실패를 구분해 기록한다. 입력 전 짧은 화면 점유 안내는 복원 기능이 있어도 유지한다.

### 상태 재현 (`-SeedConfig`·`-SeedHistory`·`-InitialPanel`)

특정 화면(등록된 작업, 실패 목록, 특정 테마)을 재현하려면 `config.json`을 만들어 넘긴다.
격리된 데이터 루트에 복사된 뒤 앱이 그것을 읽는다.

최근 동기화 이력 카드처럼 설정 파일과 분리된 저장 상태는 `sync-history.json`을 만들어
`-SeedHistory`로 넘긴다. 앱 시작 시 격리 데이터 루트에 복사되므로 실제 사용자 이력은
변경하지 않는다.

패널 전환 입력이 포그라운드 안전 차단으로 불가능한 경우에는 `-InitialPanel FileSync` 또는
`-InitialPanel AutoStart`를 사용한다. 이 값은 검증 프로세스에만 전달되는 실행 전용 환경
변수이며 제품 설정에 저장되지 않는다. 패널 전환 자체의 클릭 동작은 별도 GPUI 수용 테스트로
검증해야 한다.

- JSON을 Bash 힙독으로 쓰지 말 것 — 백슬래시가 먹혀 `Bad JSON escape`가 난다.
  Write 도구로 쓰거나 경로에 `/`를 쓴다.
- 시드가 잘못돼도 앱은 조용히 기본값으로 뜬다. **화면에 시드한 상태가 보이는지 먼저 확인한다.**

### 함정

| 함정 | 결과 | 대응 |
| --- | --- | --- |
| `-Action Stop`이 세션 루트(=격리 `appData`)를 통째로 지운다 | 같은 상태로 재시작 불가 | 재시작이 필요하면 **Stop 전에 `config.json`·`sync-history.json`을 밖으로 복사**해 다음 `-SeedConfig`·`-SeedHistory`로 넘긴다 |
| 검증 앱이 `target\release\*.exe`를 잠근다 | `cargo build --release`가 `os error 5` | 코드를 고쳤으면 **Stop → build → Start** |
| 텍스트 입력이 없다 | 임의 문자 입력 검증 불가 (`Key Ctrl+A`·`Drag`는 지원) | **한계로 분리해 적고 그 항목을 근거로 `PASS`를 내지 않는다.** GPUI 자체 테스트로 덮는다 |
| `APPDATA`만 바꾸면 격리되지 않는다 | 사용자의 실제 config·로그를 건드린다 | 하네스가 쓰는 `GPUI_CONVENIENCE_TOOLS_DATA_DIR`를 그대로 쓴다 |
| `PrintWindow`가 합성 중간 프레임을 잡을 수 있다 | 가상 리스트 행이 겹쳐 보이는 등 실제와 다른 그림 | 잠시 뒤 재캡처해 같은 그림이 나오는지 확인한 뒤 결론 |
| 캡처는 정지 화면이다 | 애니메이션·순간 상태는 못 잡는다 | 상태 전이는 전/후 두 장으로 나눠 캡처 |

### 파괴적 동작

검증에서 실제 데이터를 건드리지 않는다. 동기화처럼 파일을 쓰는 기능을 확인해야 하면:

- 원본은 **읽기만 하는 폴더**, 대상은 **임시 폴더**로 시드한다.
- 오래 걸리는 실행은 중간에 `중지`를 눌러 끊는다.
- 끝나면 임시 대상 폴더를 지운다. 지워졌는지 `Test-Path`로 확인한다.

### 정리 확인

`-Action Stop` 뒤 다음 정리 결과를 확인한다.

기록된 검증 PID가 종료됐고 해당 세션 루트가 제거됐는지 확인한다. 사용자 앱이나 다른 검증
세션까지 프로세스 수 0으로 만들지 않는다. `Stop` 결과의 `sessionRootExists=false`와
해당 검증 PID만 조회하면 된다.

---

## 4. 자동 테스트만 가능한 환경

지원되지 않는 화면 도구의 초기화를 시도하지 않는다. 관련 자동 테스트 또는
`scripts/Verify-Workspace.ps1`로 검증하고 꼭 필요한 화면·OS 조건만 `DESKTOP_PENDING`으로
인계한다. 에이전트 이름이 아니라 현재 런타임의 실제 지원 여부로 판단한다.
공식 캡처가 가능해도 복원 API가 없으면 입력까지 허용된 것은 아니다. 초기 시드·비활성 캡처로
표시를 확인하고 내부 조작은 GPUI 테스트로 검증한다. 필수 OS 입력은 위 표면 게이트에 따라 인계한다.

---

## 5. 보고

- 캡처 PNG 경로와 빌드를 증거로 남긴다. 같은 코드·수용 기준의 기존 증거 재사용과
  사용자 직접 확인은 공통 지침에 따라 구분하며, 새 실제 검증처럼 보고하지 않는다.
- 하네스가 덮지 못한 **필수** OS 기준만 후속 확인으로 남긴다. 내부 동작은 관련 이벤트·결과
  자동 테스트가 충분하면 완료할 수 있다. Visual Reviewer 반복 실행은 선택 검토다.
- 재현하지 못한 보고는 시도한 조건과 결과를 나열하고, 넣은 대응이 확인된 수정인지
  가설 기반인지 구분한다.
- 판정은 항목별 `PASS` / `FAIL` / `PENDING` 또는 `BLOCKED`다. 사용자 수동 확인은
  `USER_ACCEPTED`로 구분하고 수행하지 않은 조작을 성공으로 기록하지 않는다.
