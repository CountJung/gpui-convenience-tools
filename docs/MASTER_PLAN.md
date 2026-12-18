# gpui-convenience-tools — 단계 계획

GPUI 기반 다용도 데스크탑 보조 도구 모음의 단계 범위와 현재 착수 경로를 안내한다.
구현 상세·회차별 결과는 [구현 이력](IMPLEMENTATION_HISTORY.md)에 보존하며,
현재 미완료 항목의 상세 정본은 [TODO.md](TODO.md)다.

## 현재 단계

- 광고 창 축소·카카오톡 자리 회수: 사용자 실제 확인으로 수용 종료.
- 사용자 설정 복원: [기존 사용자 프로필 재시작 확인](VERIFICATION_RECORDS.md#c002-settings-evidence) 완료.
- VirtualBox 오프라인 탐색: NTFS 탐색·복사와 화면 수용에 이어 [VDI 파일 선택·취소](VERIFICATION_RECORDS.md#vde023-picker)까지 확인해 Phase O 필수 검증을 마쳤다.
- 파일 동기화: 제외 패턴·진행률·실시간 감시·링크/정션·이력까지 구현·검증 이력으로 이동.
- OpenSSL 암복호화 `SSL-001`: 2026-10-21 사용자 확인으로 수용 종료.
  구현과 반영 상태는 [구현 이력](IMPLEMENTATION_HISTORY.md#ssl001-implementation-stage),
  검증·사용자 확인은 [검증 기록](VERIFICATION_RECORDS.md#ssl001-evidence)을 따른다.
- 구조 개선: [사이드바 폭 조절·전체 저장·재시작 확인](VERIFICATION_RECORDS.md#g003-splitter-evidence) 완료.
- 범용 명칭·컴팩트 사이드바 `UX-001`: 용도별 그룹·한 줄 메뉴·설명 툴팁과 명칭 정리를 완료했다.
  구현·자동 검증·Windows 직접 관찰 범위는 [구현 이력](IMPLEMENTATION_HISTORY.md#ux001-implementation-stage)과
  [검증 기록](VERIFICATION_RECORDS.md#ux001-evidence)을 따른다.
- 타임스탬프 변환 `TIME-001`: 양방향 변환·시간대 저장·Windows 화면과 자동 검증 완료.
  [구현 이력](IMPLEMENTATION_HISTORY.md#time001-implementation-stage)과
  [검증 기록](VERIFICATION_RECORDS.md#time001-evidence)을 따른다.
- 신규 편의 기능 `E-001`~`E-004`: 2026-10-21 사용자가 전체 구현과 각 작업의 커밋·푸시를 승인했다.
  프로세스 모니터는 통합·자동/Windows 화면 검증을 완료했다. [완료 근거](VERIFICATION_RECORDS.md#e002-evidence)를 참조한다.
  클립보드 히스토리 `E-001`: 로컬 정책·보관·UI·설정 복원과 Windows 합성 화면 검증 완료.
  [구현 이력](IMPLEMENTATION_HISTORY.md#e001-implementation-stage)과
  [검증 기록](VERIFICATION_RECORDS.md#e001-evidence)을 따른다.
  빠른 실행기 `E-003`: 신뢰 등록한 로컬 대상의 명시 실행·단축키 패널 열기·설정 저장/복원 구현 완료.
  [구현 이력](IMPLEMENTATION_HISTORY.md#e003-implementation-stage)과
  [검증 기록](VERIFICATION_RECORDS.md#e003-evidence)을 따른다. Windows 격리 화면·전체 회귀 검증 완료.
  스크린샷 `E-004`: 수동 캡처·영역 선택·PNG 저장/이미지 복사·설정 복원·자동 저장·전체 저장 통합과 자동 검증 완료.
  [구현 이력](IMPLEMENTATION_HISTORY.md#e004-implementation-stage)과
  [검증 기록](VERIFICATION_RECORDS.md#e004-evidence)을 따른다. 격리 release의 합성 이미지 화면 검증 완료.
  [사용 안내](README.md#phase-e-사용-안내)와
  [안전 기본값](DEVELOPMENT_GUIDE.md#phase-e-승인-범위와-안전-기본값)을 따른다.
- macOS 확장: GitHub에서 DMG 패키징을 확인한 범위로 [수용 종료](IMPLEMENTATION_HISTORY.md#k001-close).

위 상태는 새 제품 검증 결과가 아니다. 정확한 열린 ID와 다음 조작은
[TODO.md](TODO.md), 게이트 상태는 [VERIFICATION.md](VERIFICATION.md)를 따른다.

TIME·E 작업의 Git 반영·후속 결과는 [검증 기록](VERIFICATION_RECORDS.md)을 따른다.
전체 구현 승인은 기존 사용자 설정 변경·실제 사용자 프로세스 종료·민감정보 수집을
검증용으로 실행하라는 뜻이 아니다. 이번 착수의 전달 근거와 미검증 경계는
[검증 기록](VERIFICATION_RECORDS.md#time-e-20261021-progress)을 참조한다.

## 경계와 정본

- 현재 코드 구조·공용 유틸: [PROJECT_MAP.md](PROJECT_MAP.md)
- 패널 구성·상태 전달·설정 저장·구조 개선 규칙: [DEVELOPMENT_GUIDE.md](DEVELOPMENT_GUIDE.md)
- VDI 지원·안전 결정: [VIRTUAL_DISK_BACKENDS.md](VIRTUAL_DISK_BACKENDS.md)
- 빌드·E2E 실행법: [VERIFICATION.md](VERIFICATION.md)
- 지난 검증의 명령·수치·해시·미검증 경계: [VERIFICATION_RECORDS.md](VERIFICATION_RECORDS.md)
- 사용·설치·릴리즈 명령: [README.md](README.md)

## 구현 완료 단계

[구현 이력](IMPLEMENTATION_HISTORY.md)의 각 단계에서 당시 구현·커밋·검증 경계를 찾는다.
이력의 '진행 예정'·'착수' 표기는 당시 상태이며 현재 대기열이 아니다.
2026-11-19 UI/UX 점검 6건(UX-003~008)은 아래 완료 이력으로 이관했다.

- [UX-008 — 최소 창에서 주요 조작과 결과 도달](IMPLEMENTATION_HISTORY.md#ux008-implementation-stage): 에이전트 검증 완료.
- [UX-006 — 프로세스 경로와 로그 원문 확인](IMPLEMENTATION_HISTORY.md#ux006-implementation-stage)
- [UX-004 — 좁은 창의 광고 차단 목록과 설정](IMPLEMENTATION_HISTORY.md#ux004-implementation-stage)
- [UX-007 — 서비스·자동 시작 버튼의 상태와 권한](IMPLEMENTATION_HISTORY.md#ux007-implementation-stage)
- [UX-005 — 좁은 VDI 파일 목록에서 모든 열에 접근](IMPLEMENTATION_HISTORY.md#ux005-implementation-stage)
- [UX-003 — Windows 서비스 목록 우선 배치](IMPLEMENTATION_HISTORY.md#ux003-implementation-stage)

- [UX-002 — 검증 도구의 입력 직후 복원](IMPLEMENTATION_HISTORY.md#ux002-implementation-stage): 모의 검증 완료.
- [UX-001 — 범용 명칭과 컴팩트 사이드바](IMPLEMENTATION_HISTORY.md#ux001-implementation-stage):
  명칭·그룹·한 줄 메뉴·툴팁과 자동 검증·Windows 직접 관찰 완료.
- [E-001 — 클립보드 히스토리](IMPLEMENTATION_HISTORY.md#e001-implementation-stage):
  로컬 정책·보관·UI·설정 복원과 Windows 합성 화면 검증 완료.
- [E-003 — 빠른 실행기](IMPLEMENTATION_HISTORY.md#e003-implementation-stage):
  신뢰 대상 등록·명시 실행·단축키 패널 열기·설정 저장/복원과 Windows 격리 화면·전체 회귀 검증 완료.
- [E-004 — 스크린샷 도구](IMPLEMENTATION_HISTORY.md#e004-implementation-stage):
  수동 캡처·선택·저장/복사·설정 복원·자동/전체 저장 통합과 자동 검증 완료. 실제 UI PNG 확인은 대기 중이다.

## 2026-10-19 — 문서 체계 간소화

전역 docs-canon 기준을 적용해 현재 단계·열린 작업·현재 검증 절차와 과거 근거를 분리했다.
이 작업은 문서 전용이며 제품 실행·설정·VDI 안전 계약을 변경하지 않았다.
검증은 문서 링크/도달성·열린 ID 대응·구조 assertion·diff 형식과 내용 검토로 한정한다.
