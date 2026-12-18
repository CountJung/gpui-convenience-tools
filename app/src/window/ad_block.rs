//! 웹뷰 광고 차단 패널.
//!
//! 좌측(기능 영역)은 차단 상태와 등록된 타겟 앱 목록을,
//! 우측(설정 영역)은 스캔 주기와 실행 중인 프로세스 추가 UI를 담당한다.
//! 두 영역이 들어가지 않으면 대상 목록을 우선하고 설정은 같은 자리에서 연다.
//!
//! ## 동작 원리
//! 타겟 프로세스 트리의 보이는 광고 후보를 `EnumWindows`로 찾은 뒤, 후보 창을
//! 0×0으로 축소하고 입력을 비활성화한다. 최상위 창에는 소유자·도구 창 경계를
//! 적용하고, 자식 창은 명시적인 WebView 클래스 필터를 설정한 경우에만 확인한다.

use gpui::{
    div, px, AnyElement, Context, InteractiveElement, IntoElement, ParentElement,
    StatefulInteractiveElement, Styled, Window,
};
use gpui_component::{h_flex, theme::ActiveTheme, tooltip::Tooltip, v_flex};

use crate::app::{AppRoot, IntervalTarget};
use crate::window::ui::{self, Tone};
use crate::window::{balanced_split, scroll_pane, SETTINGS_PANE_MIN_WIDTH};

const FEATURE_PANE_MIN_WIDTH: gpui::Pixels = px(320.0);

pub fn render(this: &mut AppRoot, window: &mut Window, cx: &mut Context<AppRoot>) -> AnyElement {
    let left_scroll = this.ad_block.left_scroll.clone();
    let right_scroll = this.ad_block.right_scroll.clone();

    let compact = this.ad_block.compact;
    let mut body = v_flex().relative().size_full().min_w_0().min_h_0();
    let content = if compact {
        let open = this.ad_block.settings_open;
        body = body.child(
            h_flex().justify_end().flex_shrink_0().child(
                ui::action_button(
                    "ad-settings-toggle",
                    if open {
                        "대상 목록으로"
                    } else {
                        "광고 차단 설정"
                    },
                    ui::Size::Sm,
                    ui::ButtonStyle::neutral(cx),
                    cx.listener(|this, _, _, cx| {
                        this.ad_block.settings_open = !this.ad_block.settings_open;
                        cx.notify();
                    }),
                )
                .debug_selector(|| "ad-settings-toggle".into()),
            ),
        );
        if open {
            scroll_pane(
                "ad-block-right",
                &right_scroll,
                render_settings(this, window, cx),
            )
        } else {
            scroll_pane(
                "ad-block-left",
                &left_scroll,
                render_status_and_targets(this, cx),
            )
        }
    } else {
        balanced_split(
            "ad-block-split",
            FEATURE_PANE_MIN_WIDTH,
            SETTINGS_PANE_MIN_WIDTH,
            scroll_pane(
                "ad-block-left",
                &left_scroll,
                render_status_and_targets(this, cx),
            ),
            scroll_pane(
                "ad-block-right",
                &right_scroll,
                render_settings(this, window, cx),
            ),
        )
    };
    let owner = cx.entity();
    body.child(div().flex_1().min_h_0().min_w_0().child(content))
        .child(
            gpui::canvas(
                move |bounds, _, cx| {
                    let narrow = bounds.size.width
                        < FEATURE_PANE_MIN_WIDTH + SETTINGS_PANE_MIN_WIDTH + px(1.);
                    if narrow != compact {
                        let owner = owner.clone();
                        cx.defer(move |cx| {
                            owner.update(cx, |this, cx| {
                                if this.ad_block.compact != narrow {
                                    this.ad_block.compact = narrow;
                                    this.ad_block.settings_open = false;
                                    cx.notify();
                                }
                            })
                        });
                    }
                },
                |_, _, _, _| {},
            )
            .absolute()
            .size_full(),
        )
        .into_any_element()
}

// ─────────────────────────────────────────────
// 좌측: 상태 + 타겟 목록
// ─────────────────────────────────────────────

fn render_status_and_targets(this: &mut AppRoot, cx: &mut Context<AppRoot>) -> AnyElement {
    let theme = cx.theme();
    let fg = theme.foreground;
    let muted_fg = theme.muted_foreground;
    let border = theme.border;
    let card = theme.secondary;

    let state = this.app_state();
    let is_active = state.is_active;
    let is_running = state.is_target_running;
    let blocked_count = state.blocked_count;
    let total_targets = state.targets.len();
    let active_targets = state.targets.iter().filter(|t| t.enabled).count();

    let (svc_label, svc_tone) = if is_active {
        ("차단 동작 중", Tone::Success)
    } else {
        ("차단 중지됨", Tone::Warning)
    };
    let (tgt_label, tgt_tone) = if is_running {
        ("타겟 실행 중", Tone::Success)
    } else {
        ("타겟 미실행", Tone::Muted)
    };

    // ── 타겟 목록 ──
    let mut target_rows = v_flex();
    if state.targets.is_empty() {
        target_rows =
            target_rows.child(div().px_3().py_4().text_color(muted_fg).child(
                "등록된 타겟이 없습니다. 광고 차단 설정에서 실행 중인 프로세스를 추가하세요.",
            ));
    } else {
        for (ix, target) in state.targets.iter().enumerate() {
            let enabled = target.enabled;
            let display = target.display_name.clone();
            let process = target.process_name.clone();
            let class = target.ad_window_class.clone();

            target_rows = target_rows.child(
                v_flex()
                    .debug_selector(move || format!("ad-block-target-row-{ix}"))
                    .w_full()
                    .min_w_0()
                    .px_3()
                    .py_2()
                    .gap_1()
                    .overflow_x_hidden()
                    .border_b_1()
                    .border_color(border)
                    .hover(|s| s.bg(theme.secondary_hover))
                    .child(
                        h_flex()
                            .w_full()
                            .min_w_0()
                            .gap_2()
                            .items_center()
                            .overflow_hidden()
                            .child(
                                v_flex()
                                    .flex_1()
                                    .min_w_0()
                                    .overflow_hidden()
                                    .child(full_text(("target-name", ix), display).text_color(fg))
                                    .child(
                                        full_text(("target-process", ix), process)
                                            .debug_selector(move || {
                                                format!("ad-block-target-process-{ix}")
                                            })
                                            .text_color(muted_fg),
                                    ),
                            )
                            .child(
                                div()
                                    .w(px(56.0))
                                    .debug_selector(move || format!("ad-target-toggle-{ix}"))
                                    .flex_shrink_0()
                                    .flex()
                                    .items_center()
                                    .justify_center()
                                    .child(
                                        ui::toggle_switch(("target-switch", ix), enabled, cx)
                                            .on_click(cx.listener(
                                                move |this, checked: &bool, window, cx| {
                                                    this.set_target_enabled(
                                                        ix, *checked, window, cx,
                                                    );
                                                },
                                            )),
                                    ),
                            )
                            .child(
                                div()
                                    .id(("target-remove", ix))
                                    .w(px(36.0))
                                    .flex_shrink_0()
                                    .flex()
                                    .items_center()
                                    .justify_center()
                                    .rounded_md()
                                    .py_1()
                                    .cursor_pointer()
                                    .text_color(theme.danger)
                                    .hover(|s| {
                                        s.bg(theme.danger).text_color(theme.danger_foreground)
                                    })
                                    .on_click(cx.listener(move |this, _ev, window, cx| {
                                        this.remove_target(ix, window, cx);
                                    }))
                                    .child("×"),
                            ),
                    )
                    .child(
                        h_flex()
                            .w_full()
                            .min_w_0()
                            .gap_2()
                            .child(
                                div()
                                    .flex_shrink_0()
                                    .text_color(muted_fg)
                                    .child("창 클래스"),
                            )
                            .child(
                                full_text(("target-class", ix), class)
                                    .flex_1()
                                    .min_w_0()
                                    .debug_selector(move || format!("ad-block-target-class-{ix}"))
                                    .text_color(muted_fg),
                            ),
                    ),
            );
        }
    }

    v_flex()
        .w_full()
        .gap_3()
        .p_1()
        .child(div().text_color(fg).child("웹뷰 광고 차단"))
        // ── 상태 카드 ──
        .child(
            div()
                .debug_selector(|| "ad-block-status-card".to_string())
                .w_full()
                .min_w_0()
                .rounded_lg()
                .p_4()
                .bg(card)
                .border_1()
                .border_color(border)
                .child(
                    v_flex()
                        .w_full()
                        .min_w_0()
                        .overflow_x_hidden()
                        .gap_3()
                        .child(
                            h_flex()
                                .gap_2()
                                .child(ui::badge(svc_label, svc_tone, ui::Size::Md, cx))
                                .child(ui::badge(tgt_label, tgt_tone, ui::Size::Md, cx)),
                        )
                        .child(
                            h_flex()
                                .w_full()
                                .min_w_0()
                                .gap_3()
                                .overflow_x_hidden()
                                .child(ui::stat_tile("누적 차단", blocked_count.to_string(), cx))
                                .child(ui::stat_tile(
                                    "활성 타겟",
                                    format!("{active_targets} / {total_targets}"),
                                    cx,
                                ))
                                .child(ui::stat_tile(
                                    "스캔 주기",
                                    crate::util::format_interval(this.scan_interval_secs),
                                    cx,
                                )),
                        ),
                ),
        )
        // ── 타겟 목록 카드 ──
        .child(
            div()
                .debug_selector(|| "ad-block-target-card".to_string())
                .w_full()
                .min_w_0()
                .rounded_lg()
                .bg(card)
                .border_1()
                .border_color(border)
                .child(
                    v_flex()
                        .w_full()
                        .min_w_0()
                        .overflow_x_hidden()
                        .child(
                            v_flex()
                                .w_full()
                                .min_w_0()
                                .px_3()
                                .py_2()
                                .gap_1()
                                .border_b_1()
                                .border_color(border)
                                .overflow_x_hidden()
                                .child(
                                    h_flex()
                                        .w_full()
                                        .min_w_0()
                                        .gap_2()
                                        .child(
                                            div()
                                                .flex_1()
                                                .min_w_0()
                                                .text_color(muted_fg)
                                                .child("표시 이름 / 프로세스"),
                                        )
                                        .child(
                                            div()
                                                .w(px(56.0))
                                                .flex_shrink_0()
                                                .text_color(muted_fg)
                                                .child("활성"),
                                        )
                                        .child(div().w(px(36.0))),
                                )
                                .child(div().text_color(muted_fg).child("창 클래스")),
                        )
                        .child(target_rows),
                ),
        )
        .into_any_element()
}

// ─────────────────────────────────────────────
// 우측: 광고 차단 설정
// ─────────────────────────────────────────────

fn render_settings(
    this: &mut AppRoot,
    window: &mut Window,
    cx: &mut Context<AppRoot>,
) -> AnyElement {
    // 주기 선택 UI는 `cx`를 가변으로 쓰므로 테마 참조를 잡기 전에 만든다.
    let interval_row = crate::window::interval::render(this, IntervalTarget::Scan, window, cx);

    let theme = cx.theme();
    let fg = theme.foreground;
    let muted_fg = theme.muted_foreground;
    let border = theme.border;
    let card = theme.secondary;
    let current_interval = this.scan_interval_secs;
    let is_active = this.app_state().is_active;
    let reclaim_enabled = this.kakao_reclaim_ad_space;

    // ── 실행 중인 프로세스 목록 ──
    let targets = this.app_state().targets.clone();
    let mut proc_rows = v_flex();
    if this.running_processes.is_empty() {
        proc_rows = proc_rows.child(
            div()
                .px_3()
                .py_3()
                .text_color(muted_fg)
                .child("표시할 프로세스가 없습니다. 새로고침을 눌러보세요."),
        );
    }
    for (ix, process_name) in this.running_processes.clone().iter().enumerate() {
        let exists = targets
            .iter()
            .any(|t| t.process_name.eq_ignore_ascii_case(process_name));
        let name = process_name.clone();

        // 두 상태의 폭을 맞춰야 행마다 오른쪽 끝이 흔들리지 않는다. 다만 고정 폭 64px은
        // '+ 추가'가 들어가지 않아 글자가 잘렸다. 최소 폭으로 두어 정렬은 지키되
        // 긴 쪽에 맞춰 늘어나게 한다.
        let action: AnyElement = if exists {
            div()
                .min_w(px(72.0))
                .flex_shrink_0()
                .whitespace_nowrap()
                .rounded_md()
                .px_2()
                .py_1()
                .bg(theme.muted)
                .text_color(muted_fg)
                .child("등록됨")
                .into_any_element()
        } else {
            div()
                .id(("proc-add", ix))
                .min_w(px(72.0))
                .flex_shrink_0()
                .whitespace_nowrap()
                .rounded_md()
                .px_2()
                .py_1()
                .cursor_pointer()
                .bg(theme.colors.list)
                .border_1()
                .border_color(border)
                .text_color(fg)
                .hover(|s| s.bg(theme.secondary_hover))
                .on_click(cx.listener(move |this, _ev, window, cx| {
                    this.add_target_process(&name, window, cx);
                }))
                .child("+ 추가")
                .into_any_element()
        };

        proc_rows = proc_rows.child(
            h_flex()
                .debug_selector(move || format!("ad-block-process-row-{ix}"))
                .w_full()
                .min_w_0()
                .h(px(34.0))
                .px_3()
                .gap_2()
                .items_center()
                .overflow_x_hidden()
                .border_b_1()
                .border_color(border)
                .hover(|s| s.bg(theme.secondary_hover))
                .child(
                    full_text(("running-process-name", ix), process_name.clone())
                        .flex_1()
                        .min_w_0()
                        .text_color(if exists { muted_fg } else { fg }),
                )
                .child(action),
        );
    }

    v_flex()
        .w_full()
        .gap_3()
        .p_1()
        .child(div().text_color(fg).child("광고 차단 설정"))
        // ── 전역 활성 + 스캔 주기 ──
        .child(
            div()
                .debug_selector(|| "ad-block-settings-card".to_string())
                .w_full()
                .min_w_0()
                .rounded_lg()
                .bg(card)
                .border_1()
                .border_color(border)
                .p_4()
                .child(
                    v_flex()
                        .w_full()
                        .min_w_0()
                        .overflow_x_hidden()
                        .gap_3()
                        .child(ui::option_row(
                            "ad-block-enable",
                            "광고 차단 사용",
                            "끄면 스캔과 창 숨김을 모두 중단합니다.",
                            is_active,
                            cx.listener(|this, checked: &bool, window, cx| {
                                this.set_service_enabled(*checked, window, cx);
                            }),
                            cx,
                        ))
                        .child(ui::option_row(
                            "kakao-reclaim-ad-space",
                            "카카오톡 광고 자리 회수 (실험적)",
                            "GUI 세션의 기본 채팅창 빈 하단 공간을 목록에 돌려줍니다. 창 구조가 다르면 적용하지 않습니다.",
                            reclaim_enabled,
                            cx.listener(|this, checked: &bool, _window, cx| {
                                this.set_kakao_reclaim_ad_space(*checked, cx);
                            }),
                            cx,
                        ))
                        .child(div().text_color(fg).child("스캔 주기"))
                        .child(div().text_color(muted_fg).child(format!(
                            "광고 창 감지 주기입니다. 현재: {}",
                            crate::util::format_interval(current_interval)
                        )))
                        .child(interval_row),
                ),
        )
        // ── 실행 중인 프로세스 ──
        .child(
            div()
                .debug_selector(|| "ad-block-process-card".to_string())
                .w_full()
                .min_w_0()
                .rounded_lg()
                .bg(card)
                .border_1()
                .border_color(border)
                .child(
                    v_flex()
                        .w_full()
                        .min_w_0()
                        .overflow_x_hidden()
                        .child(
                            h_flex()
                                .w_full()
                                .min_w_0()
                                .px_3()
                                .py_2()
                                .border_b_1()
                                .border_color(border)
                                .justify_between()
                                .overflow_x_hidden()
                                .items_center()
                                .child(
                                    div()
                                        .flex_1()
                                        .min_w_0()
                                        .overflow_hidden()
                                        .text_color(fg)
                                        .child("실행 중인 프로세스"),
                                )
                                .child(
                                    div()
                                        .id("refresh-running-processes")
                                        .flex_shrink_0()
                                        .whitespace_nowrap()
                                        .rounded_md()
                                        .px_3()
                                        .py_1()
                                        .cursor_pointer()
                                        .bg(theme.colors.list)
                                        .border_1()
                                        .border_color(border)
                                        .text_color(fg)
                                        .hover(|s| s.bg(theme.secondary_hover))
                                        .on_click(cx.listener(|this, _ev, _window, cx| {
                                            this.refresh_running_processes();
                                            cx.notify();
                                        }))
                                        .child("새로고침"),
                                ),
                        )
                        .child(
                            div()
                                .px_3()
                                .py_2()
                                .text_color(muted_fg)
                                .child("창을 가진 프로세스만 표시됩니다."),
                        )
                        .child(proc_rows),
                ),
        )
        .into_any_element()
}

// ─────────────────────────────────────────────
// 공통 조각
// ─────────────────────────────────────────────

fn full_text(id: (&'static str, usize), value: String) -> gpui::Stateful<gpui::Div> {
    let full: gpui::SharedString = value.into();
    div()
        .id(id)
        .truncate()
        .child(full.clone())
        .tooltip(move |w, cx| {
            let text = full.clone();
            Tooltip::element(move |_, _| {
                let value = text.clone();
                div()
                    .max_w(px(400.))
                    .child(value.clone())
                    .debug_selector(move || value.to_string())
            })
            .build(w, cx)
        })
}
