//! 앱 루트 엔티티.
//!
//! GPUI에서 `Render`를 구현하는 유일한 엔티티로, 모든 패널의 상태를 소유하고
//! 사이드바 · 타이틀바 · 콘텐츠 영역의 최상위 레이아웃을 구성한다.
//!
//! 세부 동작은 책임별 하위 모듈로 나뉜다.
//!
//! | 모듈 | 책임 |
//! | --- | --- |
//! | [`state`] | 순수 데이터 타입 |
//! | [`inputs`] | 입력 위젯 지연 생성 |
//! | [`background`] | 스캔 · 동기화 백그라운드 스레드 |
//! | [`ops`] | 광고 차단 · 서비스 · 로그 설정 조작 |
//! | [`sync_ops`] | 파일 동기화 작업 조작 |
//! | [`events`] | 백그라운드 → UI 이벤트 처리 |

mod background;
mod clipboard_ops;
mod events;
mod inputs;
mod interval;
mod launcher_ops;
mod openssl_ops;
mod ops;
mod process_ops;
mod screenshot_ops;
mod startup;
mod state;
mod sync_ops;
mod timestamp_ops;
mod ui_state;
mod validation;
mod virtual_disk_copy;
mod virtual_disk_ops;
mod watch;

pub(crate) use interval::{IntervalPicker, IntervalTarget};
pub(crate) use virtual_disk_copy::{
    init_virtual_disk_keymap, CopySelected, EnterSelected, ParentDirectory, Refresh, SelectAll,
    VIRTUAL_DISK_KEY_CONTEXT,
};
pub(crate) use virtual_disk_ops::GuestDirectoryTreeNode;

pub use state::{ActivePanel, AppState, LogEntry, TargetApp};
use state::{PlatformEvent, ScannerState, SyncSharedState, NAV_SYSTEM, NAV_TOOLS, NAV_TOOL_GROUPS};
pub use ui_state::ServiceFilter;
use ui_state::{AdBlockState, ServiceState, SyncState};
pub(crate) use validation::panel_preview_size;
use validation::{initial_panel_from_validation_env, seed_validation_virtual_disk};
use virtual_disk_ops::VirtualDiskSession;

use gpui::{
    div, px, AnyElement, Context, Entity, InteractiveElement, IntoElement, ParentElement, Pixels,
    Render, ScrollHandle, StatefulInteractiveElement, Styled, Subscription, Window,
    WindowControlArea,
};
use gpui_component::{
    h_flex,
    input::InputState,
    notification::NotificationType,
    resizable::{h_resizable, resizable_panel, ResizableState},
    scroll::{Scrollbar, ScrollbarMode},
    theme::ActiveTheme,
    tooltip::Tooltip,
    v_flex, VirtualListScrollHandle, TITLE_BAR_HEIGHT,
};
use std::{
    collections::BTreeSet,
    sync::{Arc, Mutex},
    time::Duration,
};
use tokio::sync::mpsc::{unbounded_channel, UnboundedReceiver, UnboundedSender};

use crate::config::{
    default_interval_presets, load_config, normalize_interval_presets, normalize_sidebar_width,
    update_config, LogConfig, VirtualDiskConfig, DEFAULT_SIDEBAR_WIDTH,
};
use crate::platform::KakaoLayoutSnapshot;
use crate::platform::{NativePlatform, Platform};
use crate::window::{
    ad_block, dashboard, file_sync, log_view, service_mgr, service_view, settings, ui, virtual_disk,
};

#[cfg(target_os = "windows")]
use crate::platform::{hide_main_window_to_tray, set_tray_service_active, set_tray_toggle_handler};

pub struct AppRoot {
    active_panel: ActivePanel,
    pub(crate) app_state: AppState,
    pub(crate) theme_filter_query: String,
    pub(crate) theme_filter_active_only: bool,
    pub(crate) theme_filter_input: Option<Entity<InputState>>,
    pub(crate) running_processes: Vec<String>,
    pub(crate) platform: Arc<dyn Platform>,
    event_tx: UnboundedSender<PlatformEvent>,
    event_rx: UnboundedReceiver<PlatformEvent>,
    pub(crate) log_scroll_handle: VirtualListScrollHandle,
    scanner_state: Arc<Mutex<ScannerState>>,
    #[cfg_attr(test, allow(dead_code))]
    kakao_layout_state: Arc<Mutex<Option<KakaoLayoutSnapshot>>>,
    subscriptions: Vec<Subscription>,
    pub(crate) scan_interval_secs: u32,
    pub(crate) kakao_reclaim_ad_space: bool,
    pub(crate) sidebar_width: f32,
    /// 스캔 주기·감시 주기가 공유하는 주기 선택 상태.
    pub(crate) interval_picker: IntervalPicker,

    // ── 기능별 패널 상태 ──
    pub(crate) services: ServiceState,
    pub(crate) sync: SyncState,
    pub(crate) ad_block: AdBlockState,
    pub(crate) openssl: openssl_ops::OpenSslState,
    pub(crate) timestamp: timestamp_ops::TimestampState,
    pub(crate) process_monitor: process_ops::ProcessMonitorState,
    pub(crate) clipboard: clipboard_ops::ClipboardState,
    pub(crate) launcher: launcher_ops::LauncherState,
    pub(crate) screenshot: screenshot_ops::ScreenshotState,

    // ── VirtualBox 오프라인 디스크 탐색 ──
    pub(crate) virtual_disk: VirtualDiskSession,
    pub(crate) virtual_disk_page_scroll: ScrollHandle,

    // ── 로그 설정 ──
    pub(crate) log_config: LogConfig,

    sidebar_scroll_handle: ScrollHandle,
    content_scroll_handle: ScrollHandle,
}

impl AppRoot {
    pub(crate) fn app_state(&self) -> &AppState {
        &self.app_state
    }

    /// 사이드바 상단의 전역 스위치 한 줄.
    ///
    /// 앱을 켜두기만 해도 스스로 도는 기능은 패널에 들어가지 않고도 끌 수 있어야 하므로
    /// 여기에 모은다. 광고 차단과 파일 동기화가 같은 모양을 쓴다.
    fn render_sidebar_switch(
        &self,
        id: &'static str,
        label: &'static str,
        enabled: bool,
        on_toggle: impl Fn(&mut Self, bool, &mut Window, &mut Context<Self>) + 'static,
        cx: &mut Context<Self>,
    ) -> AnyElement {
        let theme = cx.theme();
        let accent = theme.sidebar_accent;
        let accent_foreground = theme.sidebar_accent_foreground;

        div()
            .rounded_md()
            .p_2()
            .bg(accent)
            .child(
                h_flex()
                    .justify_between()
                    .items_center()
                    .child(div().text_color(accent_foreground).child(label))
                    // `Switch`는 debug_selector를 직접 받지 않으므로 감싼 div가 대신 단다.
                    .child(div().debug_selector(move || id.to_string()).child(
                        ui::toggle_switch(id, enabled, cx).on_click(cx.listener(
                            move |this, checked: &bool, window, cx| {
                                on_toggle(this, *checked, window, cx);
                            },
                        )),
                    )),
            )
            .into_any_element()
    }

    /// 광고 차단 전역 스위치. Win32 창 조작 전용이라 다른 OS에는 두지 않는다.
    #[cfg(target_os = "windows")]
    fn render_ad_block_toggle(&self, cx: &mut Context<Self>) -> Option<AnyElement> {
        Some(self.render_sidebar_switch(
            "global-enable-switch",
            "광고 차단",
            self.app_state.is_active,
            |this, checked, window, cx| this.set_service_enabled(checked, window, cx),
            cx,
        ))
    }

    #[cfg(not(target_os = "windows"))]
    fn render_ad_block_toggle(&self, _cx: &mut Context<Self>) -> Option<AnyElement> {
        None
    }

    /// 파일 동기화 자동 실행 전역 스위치. 모든 플랫폼에 있다.
    fn render_file_sync_toggle(&self, cx: &mut Context<Self>) -> AnyElement {
        self.render_sidebar_switch(
            "global-sync-switch",
            "파일 동기화",
            self.sync.enabled,
            |this, checked, window, cx| this.set_sync_enabled(checked, window, cx),
            cx,
        )
    }

    fn render_window_controls(&self, window: &mut Window, cx: &mut Context<Self>) -> AnyElement {
        let theme = cx.theme();
        let is_maximized = window.is_maximized();

        h_flex()
            .items_center()
            .h_full()
            .child(
                div()
                    .id("title-min")
                    .w(px(40.0))
                    .h_full()
                    .flex()
                    .items_center()
                    .justify_center()
                    .cursor_pointer()
                    .text_color(theme.foreground)
                    .hover(|s| s.bg(theme.secondary_hover))
                    .active(|s| s.bg(theme.secondary_active))
                    .on_click(cx.listener(|_, _, window, _| {
                        window.minimize_window();
                    }))
                    .child("-")
                    .window_control_area(WindowControlArea::Min),
            )
            .child(
                div()
                    .id("title-max")
                    .w(px(40.0))
                    .h_full()
                    .flex()
                    .items_center()
                    .justify_center()
                    .cursor_pointer()
                    .text_color(theme.foreground)
                    .hover(|s| s.bg(theme.secondary_hover))
                    .active(|s| s.bg(theme.secondary_active))
                    .on_click(cx.listener(|_, _, window, _| {
                        window.zoom_window();
                    }))
                    .child(if is_maximized { "❐" } else { "□" })
                    .window_control_area(WindowControlArea::Max),
            )
            .child(
                div()
                    .id("title-close")
                    .w(px(40.0))
                    .h_full()
                    .flex()
                    .items_center()
                    .justify_center()
                    .cursor_pointer()
                    .text_color(theme.foreground)
                    .hover(|s| s.bg(theme.danger).text_color(theme.danger_foreground))
                    .active(|s| {
                        s.bg(theme.danger_active)
                            .text_color(theme.danger_foreground)
                    })
                    .on_click(cx.listener(|this, _, window, cx| {
                        if let Err(err) = this.save_current_config() {
                            log::error!("창 닫기 전 설정 저장 실패: {err:#}");
                        }
                        #[cfg(target_os = "windows")]
                        {
                            if let Err(err) = hide_main_window_to_tray() {
                                log::error!("트레이로 숨기기 실패: {err}");
                                window.remove_window();
                            } else {
                                this.push_log("INFO", "창을 트레이로 보냈습니다.".to_string());
                                this.notify_toast(
                                    "트레이에서 계속 실행됩니다",
                                    NotificationType::Info,
                                    window,
                                    cx,
                                );
                                cx.notify();
                            }
                        }

                        #[cfg(not(target_os = "windows"))]
                        {
                            let _ = this;
                            window.remove_window();
                        }
                    }))
                    .child("×"),
            )
            .into_any_element()
    }

    fn nav_row(theme: &gpui_component::theme::Theme, active: bool) -> gpui::Div {
        div()
            .w_full()
            .h(px(32.0))
            .flex()
            .items_center()
            .px_2()
            .text_sm()
            .min_w_0()
            .rounded_md()
            .border_1()
            .border_color(theme.sidebar_border)
            .cursor_pointer()
            .bg(if active {
                theme.sidebar_primary
            } else {
                theme.sidebar
            })
    }

    /// 사이드바 그룹 하나를 그린다.
    fn render_nav_group(
        &self,
        title: &'static str,
        items: &[(ActivePanel, &'static str, &'static str)],
        cx: &mut Context<Self>,
    ) -> AnyElement {
        let theme = cx.theme();
        let sidebar_fg = theme.sidebar_foreground;
        let active_fg = theme.sidebar_primary_foreground;
        let muted_fg = theme.muted_foreground;
        let group_border = theme.sidebar_border;

        let mut item_list = v_flex().w_full().gap(px(2.0));

        for (panel, label, description) in items {
            let panel = *panel;
            let label = *label;
            let description = *description;
            let is_active = self.active_panel == panel;

            item_list = item_list.child(
                Self::nav_row(theme, is_active)
                    .id(("nav-item", label.as_ptr() as usize))
                    .debug_selector(move || format!("nav-item-{label}"))
                    .hover(|s| s.bg(theme.sidebar_accent))
                    .tooltip(move |window, cx| Tooltip::new(description).build(window, cx))
                    .on_click(cx.listener(move |this, _ev, window, cx| {
                        this.activate_panel(panel, window, cx);
                    }))
                    .child(
                        div()
                            .debug_selector(move || format!("nav-label-{label}"))
                            .w_full()
                            .min_w_0()
                            .whitespace_nowrap()
                            .overflow_hidden()
                            .text_color(if is_active { active_fg } else { sidebar_fg })
                            .child(label),
                    ),
            );
        }

        v_flex()
            .debug_selector(move || format!("nav-group-{title}"))
            .w_full()
            .gap_1()
            .child(div().px_2().text_xs().text_color(muted_fg).child(title))
            .child(
                div()
                    .rounded_lg()
                    .border_1()
                    .border_color(group_border)
                    .p_1()
                    .child(item_list),
            )
            .into_any_element()
    }

    fn activate_panel(&mut self, panel: ActivePanel, window: &mut Window, cx: &mut Context<Self>) {
        match panel {
            ActivePanel::Dashboard | ActivePanel::AdBlock => {
                self.refresh_target_status(window, cx);
                if panel == ActivePanel::AdBlock && self.running_processes.is_empty() {
                    self.refresh_running_processes();
                }
            }
            ActivePanel::Services => {
                if self.services.items.is_empty() {
                    self.refresh_sys_services();
                }
            }
            ActivePanel::FileSync => {
                if self.sync.selected_job.is_none() && !self.sync.jobs.is_empty() {
                    self.select_sync_job(0, window, cx);
                }
            }
            ActivePanel::VirtualDisk => {}
            _ => {}
        }

        self.active_panel = panel;
        cx.notify();
    }
}

impl Render for AppRoot {
    fn render(&mut self, window: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        self.process_pending_events(window, cx);

        let window_controls = self.render_window_controls(window, cx);

        let panel: AnyElement = match self.active_panel {
            ActivePanel::Dashboard => dashboard::render(self, cx),
            ActivePanel::AdBlock => ad_block::render(self, window, cx),
            ActivePanel::FileSync => file_sync::render(self, window, cx),
            ActivePanel::VirtualDisk => virtual_disk::render(self, window, cx),
            ActivePanel::OpenSsl => crate::window::openssl::render(self, window, cx),
            ActivePanel::Timestamp => crate::window::timestamp::render(self, window, cx),
            ActivePanel::ProcessMonitor => crate::window::process::render(self, window, cx),
            ActivePanel::ClipboardHistory => crate::window::clipboard::render(self, window, cx),
            ActivePanel::QuickLauncher => crate::window::launcher::render(self, window, cx),
            ActivePanel::Screenshot => crate::window::screenshot::render(self, window, cx),
            ActivePanel::Services => service_mgr::render(self, window, cx),
            ActivePanel::AutoStart => service_view::render(self, window, cx),
            ActivePanel::Logs => log_view::render(self, cx),
            ActivePanel::Settings => settings::render(self, window, cx),
        };

        let nav_overview = self.render_nav_group(
            "개요",
            &[(ActivePanel::Dashboard, "대시보드", "전체 상태 요약")],
            cx,
        );
        let nav_tools: Vec<_> = NAV_TOOL_GROUPS
            .iter()
            .filter_map(|(group, title)| {
                let items: Vec<_> = NAV_TOOLS
                    .iter()
                    .copied()
                    .filter(|(panel, _, _)| panel.tool_group() == Some(*group))
                    .collect();
                (!items.is_empty()).then(|| self.render_nav_group(title, &items, cx))
            })
            .collect();
        let nav_system = self.render_nav_group("시스템", &NAV_SYSTEM, cx);
        let ad_block_toggle = self.render_ad_block_toggle(cx);
        let file_sync_toggle = self.render_file_sync_toggle(cx);

        let theme = cx.theme();
        let background = theme.background;
        let sidebar = theme.sidebar;
        let sidebar_border = theme.sidebar_border;
        let sidebar_fg = theme.sidebar_foreground;
        let border = theme.border;

        // 스플리터·가상 리스트를 쓰는 패널은 높이를 스스로 채우므로
        // 바깥에서 스크롤을 걸지 않는다.
        let fills_height = matches!(
            self.active_panel,
            ActivePanel::Logs
                | ActivePanel::Services
                | ActivePanel::AdBlock
                | ActivePanel::FileSync
                | ActivePanel::VirtualDisk
                | ActivePanel::OpenSsl
                | ActivePanel::Timestamp
                | ActivePanel::ProcessMonitor
                | ActivePanel::ClipboardHistory
                | ActivePanel::QuickLauncher
                | ActivePanel::Screenshot
        );
        let sidebar_scroll = self.sidebar_scroll_handle.clone();
        let content_scroll = self.content_scroll_handle.clone();
        let initial_sidebar_width = px(normalize_sidebar_width(self.sidebar_width));

        v_flex()
            .size_full()
            .bg(background)
            .child(
                h_flex()
                    .h(TITLE_BAR_HEIGHT)
                    .border_b_1()
                    .border_color(theme.title_bar_border)
                    .bg(theme.title_bar)
                    .child(
                        h_flex()
                            .id("custom-title-drag")
                            .h_full()
                            .flex_1()
                            .items_center()
                            .px_3()
                            .window_control_area(WindowControlArea::Drag)
                            .child(
                                div()
                                    .text_color(theme.foreground)
                                    .child("gpui-convenience-tools"),
                            ),
                    )
                    .child(window_controls),
            )
            .child(
                div().flex_1().min_h_0().child(
                    h_resizable("app-shell-split")
                        .on_resize(cx.listener(|this, state: &Entity<ResizableState>, _, cx| {
                            let Some(width) =
                                state.read(cx).sizes().first().map(|size| size.as_f32())
                            else {
                                return;
                            };
                            let width = normalize_sidebar_width(width);
                            this.sidebar_width = width;
                            #[cfg(test)]
                            if !this.sync.external_side_effects_enabled {
                                return;
                            }
                            if let Err(err) = update_config(|config| config.sidebar_width = width) {
                                log::warn!("사이드바 폭 저장 실패: {err}");
                            }
                        }))
                        .child(
                            resizable_panel()
                                .size(initial_sidebar_width)
                                .size_range(px(200.0)..px(360.0))
                                .child(
                                    div()
                                        .debug_selector(|| "sidebar-pane".to_string())
                                        .size_full()
                                        .min_h_0()
                                        .bg(sidebar)
                                        .border_r_1()
                                        .border_color(sidebar_border)
                                        .child(crate::window::scroll_pane(
                                            "sidebar-scroll",
                                            &sidebar_scroll,
                                            v_flex()
                                                .w_full()
                                                .p_2()
                                                .gap_2()
                                                .child(
                                                    div()
                                                        .px_2()
                                                        .py_1()
                                                        .text_color(sidebar_fg)
                                                        .child("GPUI 편의 도구"),
                                                )
                                                .children(ad_block_toggle)
                                                .child(file_sync_toggle)
                                                .child(nav_overview)
                                                .children(nav_tools)
                                                .child(nav_system)
                                                .into_any_element(),
                                        )),
                                ),
                        )
                        .child(resizable_panel().size_range(px(520.0)..Pixels::MAX).child({
                            let outer = div()
                                .debug_selector(|| "content-pane".to_string())
                                .size_full()
                                .min_w_0()
                                .min_h_0()
                                .relative()
                                .border_l_1()
                                .border_color(border);

                            if fills_height {
                                outer.child(
                                    div()
                                        .id("content-area")
                                        .debug_selector(|| "content-area".to_string())
                                        .size_full()
                                        .min_w_0()
                                        .p_4()
                                        .overflow_x_hidden()
                                        .child(panel),
                                )
                            } else {
                                outer
                                    .child(
                                        div()
                                            .id("content-area")
                                            .debug_selector(|| "content-area".to_string())
                                            .size_full()
                                            .min_w_0()
                                            .p_4()
                                            .overflow_x_hidden()
                                            .overflow_y_scroll()
                                            .track_scroll(&content_scroll)
                                            .child(panel),
                                    )
                                    .child(
                                        div()
                                            .absolute()
                                            .top_0()
                                            .left_0()
                                            .right_0()
                                            .bottom_0()
                                            .child(
                                                Scrollbar::vertical(&content_scroll)
                                                    .mode(ScrollbarMode::Always),
                                            ),
                                    )
                            }
                        })),
                ),
            )
    }
}

#[cfg(not(test))]
impl Drop for AppRoot {
    fn drop(&mut self) {
        if let Ok(mut scanner) = self.scanner_state.lock() {
            scanner.service_enabled = false;
            scanner.kakao_reclaim_ad_space = false;
        }
        background::sync_kakao_layout(
            self.platform.as_ref(),
            &self.kakao_layout_state,
            &self.scanner_state,
            false,
            [],
        );
        if let Err(err) = self.save_current_config() {
            log::error!("앱 종료 시 설정 저장 실패: {err:#}");
        }
    }
}

#[cfg(test)]
mod tests;
