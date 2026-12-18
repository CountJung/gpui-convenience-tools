//! 파일 동기화 패널 조작·진행 표시줄·로그 요약 회귀 테스트.

use super::*;

/// Existing absolute paths long enough to stress a single-line control at 920/360.
fn long_sync_paths(_fixture: &crate::config::tests::IsolatedDataDir) -> (String, String, String) {
    let base = crate::config::data_dir()
        .join("departmental-project-archive")
        .join("release-verification-and-acceptance")
        .join("quarterly-synchronization-snapshots");
    let paths = ["source-original", "target-archive", "source-revised"].map(|leaf| {
        let path = base.join(leaf);
        std::fs::create_dir_all(&path).expect("create real long-path fixture");
        path.display().to_string()
    });
    let [source, target, revised] = paths;
    (source, target, revised)
}

#[gpui::test]
fn file_sync_unified_page_uses_full_width_and_scrolls_to_last_record(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = test_app_root(ActivePanel::FileSync);
        root.sync.jobs = (0..12)
            .map(|index| SyncJob {
                name: format!("검증 작업 {index}"),
                source: format!(r"D:\validation\source-{index}"),
                target: format!(r"D:\validation\target-{index}"),
                ..SyncJob::default()
            })
            .collect();
        root.sync.selected_job = Some(0);
        root.sync.failures = (0..12)
            .map(|index| SyncFailure {
                path: format!("failure-{index}.txt"),
                reason: "검증용 공유 위반".to_string(),
            })
            .collect();
        root
    });

    cx.simulate_resize(size(
        px(MIN_SUPPORTED_WINDOW_WIDTH),
        px(COMPACT_WINDOW_HEIGHT),
    ));
    refresh(cx);

    let job_card = cx
        .debug_bounds("file-sync-job-list-card")
        .expect("job list card should be rendered");
    let settings_card = cx
        .debug_bounds("file-sync-settings-card")
        .expect("settings card should be rendered");
    let failures_card = cx
        .debug_bounds("file-sync-failures-card")
        .expect("failures card should be rendered");
    let viewport = cx
        .debug_bounds("file-sync-page")
        .expect("File Sync viewport should be rendered");
    assert!(
        (job_card.origin.x - settings_card.origin.x).abs() <= px(1.0)
            && (job_card.size.width - settings_card.size.width).abs() <= px(1.0)
            && (job_card.origin.x - failures_card.origin.x).abs() <= px(1.0)
            && (job_card.size.width - failures_card.size.width).abs() <= px(1.0),
        "all File Sync sections should share one full-width layout: \
         jobs={job_card:?}, settings={settings_card:?}, failures={failures_card:?}"
    );
    assert!(
        job_card.size.width >= viewport.size.width - px(24.0),
        "File Sync sections should fill the viewport width within page padding: \
         viewport={viewport:?}, jobs={job_card:?}"
    );
    let max_scroll = cx.update(|_, app| view.read(app).sync.page_scroll.max_offset().y);
    assert!(
        max_scroll > px(0.0),
        "compact unified File Sync page should overflow"
    );

    wheel_to_end(cx, "file-sync-page", -10000.0);
    let offset = cx.update(|_, app| view.read(app).sync.page_scroll.offset().y);
    assert!(
        offset < px(0.0),
        "wheel input should move the unified page scroll offset"
    );
    assert_inside_viewport(cx, "file-sync-page", "sync-failure-row-11");
}

#[gpui::test]
fn file_sync_watch_mode_toggle_updates_selected_job(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = test_app_root(ActivePanel::FileSync);
        root.sync.jobs = vec![SyncJob::default()];
        root.sync.selected_job = Some(0);
        root
    });

    cx.simulate_resize(size(px(DEFAULT_WINDOW_WIDTH), px(1200.0)));
    refresh(cx);

    cx.update(|_, app| {
        assert_eq!(
            view.read(app).sync.jobs[0].watch_mode,
            crate::config::WatchMode::Interval
        );
    });

    click_option_switch(cx, "sync-opt-realtime-row");
    cx.update(|_, app| {
        assert_eq!(
            view.read(app).sync.jobs[0].watch_mode,
            crate::config::WatchMode::Realtime
        );
    });

    click_option_switch(cx, "sync-opt-realtime-row");
    cx.update(|_, app| {
        assert_eq!(
            view.read(app).sync.jobs[0].watch_mode,
            crate::config::WatchMode::Interval
        );
    });
}

#[gpui::test]
fn file_sync_watch_fallback_downgrades_and_logs(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = test_app_root(ActivePanel::FileSync);
        root.sync.jobs = vec![SyncJob {
            watch_mode: crate::config::WatchMode::Realtime,
            ..SyncJob::default()
        }];
        root.sync.selected_job = Some(0);
        root
    });

    cx.simulate_resize(size(px(DEFAULT_WINDOW_WIDTH), px(1200.0)));
    refresh(cx);
    let (id, tx) = cx.update(|_, app| {
        let root = view.read(app);
        (root.sync.jobs[0].id.clone(), root.event_tx.clone())
    });
    tx.send(PlatformEvent::SyncWatchFallback {
        id,
        reason: "검증용 감시 오류".to_string(),
    })
    .expect("watch fallback should enter the event channel");

    cx.update(|window, app| {
        view.update(app, |root, cx| root.process_pending_events(window, cx));
    });
    refresh(cx);

    cx.update(|_, app| {
        let root = view.read(app);
        assert_eq!(
            root.sync.jobs[0].watch_mode,
            crate::config::WatchMode::Interval
        );
        assert!(root
            .app_state
            .log_entries
            .iter()
            .any(|entry| entry.message.contains("주기 모드로 전환했습니다")));
    });
}

#[gpui::test]
fn file_sync_exclude_patterns_editor_is_multiline_and_contained(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (_view, cx) = cx.add_window_view(|_, _| {
        let mut root = test_app_root(ActivePanel::FileSync);
        root.sync.jobs = vec![SyncJob {
            exclude_patterns: vec!["*.tmp".to_string(), "cache/**".to_string()],
            ..SyncJob::default()
        }];
        root.sync.selected_job = Some(0);
        root
    });

    for width in [MIN_SUPPORTED_WINDOW_WIDTH, 994.0, 1280.0] {
        cx.simulate_resize(size(px(width), px(DEFAULT_WINDOW_HEIGHT)));
        refresh(cx);

        let card = cx
            .debug_bounds("file-sync-settings-card")
            .expect("settings card should be rendered");
        let editor = cx
            .debug_bounds("sync-exclude-patterns-input")
            .expect("exclude patterns editor should be rendered");
        assert!(
            editor.size.height >= px(80.0),
            "exclude patterns editor should remain multiline: width={width}, bounds={editor:?}"
        );
        assert!(
            editor.size.width > px(0.0)
                && editor.size.width <= card.size.width + px(1.0)
                && editor.origin.x >= card.origin.x
                && editor.origin.x + editor.size.width
                    <= card.origin.x + card.size.width + px(1.0),
            "exclude patterns editor should stay inside settings card: width={width}, card={card:?}, editor={editor:?}"
        );
    }
}

#[test]
fn running_path_keeps_the_file_name_when_the_path_is_too_long() {
    let mut running = SyncRunning {
        id: "job".to_string(),
        label: "백업".to_string(),
        current_path: String::new(),
        total: None,
        copied: 0,
        skipped: 0,
        failed: 0,
        stopping: false,
    };

    assert_eq!(running.display_path(), "폴더를 검사하는 중…");

    running.current_path = r"docs\report.xlsx".to_string();
    assert_eq!(
        running.display_path(),
        r"docs\report.xlsx",
        "short paths are shown as-is"
    );

    running.current_path = format!(r"{}\분기보고서.xlsx", r"deeply\nested".repeat(20));
    let shortened = running.display_path();
    assert!(
        shortened.chars().count() <= 72,
        "long paths must be bounded, got {} chars",
        shortened.chars().count()
    );
    assert!(
        shortened.starts_with('…') && shortened.ends_with("분기보고서.xlsx"),
        "the head is dropped so the file name survives: {shortened}"
    );
}

#[gpui::test]
fn file_sync_status_bar_stays_visible_at_compact_height_while_running(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = test_app_root(ActivePanel::FileSync);
        root.sync.jobs = (0..12)
            .map(|index| SyncJob {
                name: format!("검증 작업 {index}"),
                ..SyncJob::default()
            })
            .collect();
        root.sync.selected_job = Some(0);
        root.sync.failures = (0..12)
            .map(|index| SyncFailure {
                path: format!("failure-{index}.txt"),
                reason: "검증용 공유 위반".to_string(),
            })
            .collect();
        root
    });

    cx.simulate_resize(size(
        px(MIN_SUPPORTED_WINDOW_WIDTH),
        px(COMPACT_WINDOW_HEIGHT),
    ));
    refresh(cx);

    // 유휴 상태에서도 표시줄은 자리를 지킨다.
    let idle_bar = cx
        .debug_bounds("file-sync-status-bar")
        .expect("idle status bar should be rendered");

    cx.update(|_, app| {
        view.update(app, |root, _| {
            root.sync.running = Some(SyncRunning {
                id: root.sync.jobs[0].id.clone(),
                label: "검증 작업 0".to_string(),
                current_path: r"docs\report\2026\분기보고서.xlsx".to_string(),
                total: Some(354),
                copied: 12,
                skipped: 340,
                failed: 2,
                stopping: false,
            });
        });
    });
    refresh(cx);

    let viewport = cx
        .debug_bounds("file-sync-page")
        .expect("File Sync viewport should be rendered");
    let status_bar = cx
        .debug_bounds("file-sync-status-bar")
        .expect("running status bar should be rendered");
    let current_file = cx
        .debug_bounds("file-sync-current-file")
        .expect("current file line should be rendered");
    let progress_bar = cx
        .debug_bounds("file-sync-progress-bar")
        .expect("running progress bar should be rendered");

    assert!(
        (status_bar.origin.x - idle_bar.origin.x).abs() <= px(1.0),
        "status bar should not shift between idle and running: idle={idle_bar:?}, running={status_bar:?}"
    );
    assert!(
        status_bar.origin.y >= viewport.origin.y + viewport.size.height - px(1.0),
        "status bar belongs below the scroll viewport, not inside it: \
         viewport={viewport:?}, bar={status_bar:?}"
    );
    assert!(
        status_bar.origin.y + status_bar.size.height <= px(COMPACT_WINDOW_HEIGHT),
        "status bar must stay on screen at the minimum supported height: {status_bar:?}"
    );
    assert!(
        current_file.size.width > px(0.0) && current_file.size.height > px(0.0),
        "current file line should occupy space: {current_file:?}"
    );
    assert!(
        progress_bar.size.width > px(0.0)
            && progress_bar.origin.x >= status_bar.origin.x
            && progress_bar.origin.x + progress_bar.size.width
                <= status_bar.origin.x + status_bar.size.width + px(1.0),
        "progress bar should stay inside the fixed status bar: bar={progress_bar:?}, status={status_bar:?}"
    );

    // 스크롤을 끝까지 내려도 표시줄은 같은 자리에 남는다.
    wheel_to_end(cx, "file-sync-page", -10000.0);
    let after_scroll = cx
        .debug_bounds("file-sync-status-bar")
        .expect("status bar should survive scrolling");
    assert!(
        (after_scroll.origin.y - status_bar.origin.y).abs() <= px(1.0),
        "status bar is fixed, so scrolling must not move it: \
         before={status_bar:?}, after={after_scroll:?}"
    );
}

#[gpui::test]
fn file_sync_stop_button_requests_cancellation_and_clears_pending_queue(cx: &mut TestAppContext) {
    let fixture = crate::config::tests::IsolatedDataDir::new("ux008-stop");
    let (source, target, _) = long_sync_paths(&fixture);
    let current = std::path::Path::new(&source).join("quarterly-release-report.xlsx");
    std::fs::write(&current, b"fixture").unwrap();
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = compact_root(ActivePanel::FileSync);
        root.sync.jobs = vec![
            SyncJob {
                source,
                target,
                ..SyncJob::default()
            },
            SyncJob::default(),
        ];
        root.sync.selected_job = Some(0);
        root
    });

    resize_compact(cx);

    // 유휴 상태에서 누르면 중지 요청이 생기지 않는다.
    reach_compact_control(cx, "file-sync-page", "sync-stop");
    click_debug_element(cx, "sync-stop");
    cx.update(|_, app| {
        let root = view.read(app);
        let shared = root.sync.shared.lock().expect("sync shared state");
        assert!(
            !shared.cancel.load(AtomicOrdering::Relaxed),
            "an idle stop press must not arm cancellation for the next run"
        );
    });

    // 실행 중 + 대기 큐가 있는 상태로 만든 뒤 중지한다.
    let second_id = cx.update(|_, app| {
        view.update(app, |root, _| {
            let running_id = root.sync.jobs[0].id.clone();
            let queued_id = root.sync.jobs[1].id.clone();
            root.sync.running = Some(SyncRunning {
                id: running_id,
                label: "검증 작업".to_string(),
                current_path: current.display().to_string(),
                total: Some(3),
                copied: 1,
                skipped: 0,
                failed: 0,
                stopping: false,
            });
            root.sync.shared.lock().expect("sync shared state").run_now = vec![queued_id.clone()];
            queued_id
        })
    });
    refresh(cx);

    wheel_to_end(cx, "file-sync-page", -180.);
    let offset = cx.update(|_, app| view.read(app).sync.page_scroll.offset().y);
    assert!(
        offset < px(0.),
        "wheel did not scroll running page: {offset:?}"
    );
    reach_compact_control(cx, "content-area", "file-sync-status-bar");
    reach_compact_control(cx, "file-sync-status-bar", "file-sync-current-file");
    reach_compact_control(cx, "file-sync-page", "sync-stop");
    click_debug_element(cx, "sync-stop");

    cx.update(|_, app| {
        let root = view.read(app);
        assert!(
            root.sync
                .running
                .as_ref()
                .expect("still running until the engine reports back")
                .stopping,
            "the stop press should mark the run as stopping"
        );
        let shared = root.sync.shared.lock().expect("sync shared state");
        assert!(
            shared.cancel.load(AtomicOrdering::Relaxed),
            "the engine cancel flag should be armed"
        );
        assert!(
            !shared.run_now.contains(&second_id),
            "stopping should also drop jobs still waiting in the manual queue"
        );
    });
}

#[gpui::test]
fn sync_failures_log_one_summary_line_instead_of_one_entry_per_file(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = test_app_root(ActivePanel::FileSync);
        root.sync.jobs = vec![SyncJob::default()];
        root.sync.selected_job = Some(0);
        root.app_state.log_entries.clear();
        // 이 테스트는 로그 기록만 검증한다. 실패 토스트는 gpui-component `Root`가 필요해
        // 테스트 창에서 띄울 수 없으므로 끈다.
        root.sync.notify_enabled = false;
        root
    });

    cx.simulate_resize(size(px(DEFAULT_WINDOW_WIDTH), px(DEFAULT_WINDOW_HEIGHT)));
    refresh(cx);

    let id = cx.update(|_, app| view.read(app).sync.jobs[0].id.clone());
    let failures: Vec<SyncFailure> = (0..25)
        .map(|index| SyncFailure {
            path: format!("locked-{index}.xlsx"),
            reason: "다른 프로세스가 파일을 사용 중입니다(공유 위반). (code 32)".to_string(),
        })
        .collect();

    cx.update(|window, app| {
        view.update(app, |root, cx| {
            root.handle_sync_finished(
                id.clone(),
                "야간 백업".to_string(),
                SyncOutcome {
                    copied: 4,
                    failures: failures.clone(),
                    truncated_failures: 7,
                    ..SyncOutcome::default()
                },
                window,
                cx,
            );
        });
    });
    refresh(cx);

    cx.update(|_, app| {
        let root = view.read(app);
        let error_lines: Vec<&str> = root
            .app_state
            .log_entries
            .iter()
            .filter(|entry| entry.level == "ERROR")
            .map(|entry| entry.message.as_str())
            .collect();

        assert_eq!(
            error_lines.len(),
            1,
            "32 failures must collapse into a single log line, got: {error_lines:?}"
        );
        assert!(
            error_lines[0].contains("25건") && error_lines[0].contains("7건"),
            "the summary should carry both recorded and omitted counts: {}",
            error_lines[0]
        );
        assert!(
            !error_lines[0].contains("locked-0.xlsx"),
            "per-file paths belong to the failure list, not the log: {}",
            error_lines[0]
        );
        assert_eq!(
            root.sync.failures.len(),
            25,
            "the failure list itself still keeps every recorded entry"
        );
    });
}

#[gpui::test]
fn background_sync_event_wakes_render_without_additional_user_input(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, cx| {
        let mut root = test_app_root(ActivePanel::FileSync);
        root.sync.jobs = vec![SyncJob::default()];
        root.sync.selected_job = Some(0);
        AppRoot::start_event_refresh_loop(cx);
        root
    });

    cx.simulate_resize(size(px(DEFAULT_WINDOW_WIDTH), px(DEFAULT_WINDOW_HEIGHT)));
    refresh(cx);

    let wake_observed = Rc::new(Cell::new(false));
    let wake_observed_for_subscription = Rc::clone(&wake_observed);
    let _wake_subscription = cx.cx.update(|app| {
        app.observe(&view, move |_, _| {
            wake_observed_for_subscription.set(true);
        })
    });

    let (id, tx) = cx.update(|_, app| {
        let root = view.read(app);
        (root.sync.jobs[0].id.clone(), root.event_tx.clone())
    });
    tx.send(PlatformEvent::SyncFinished {
        id: id.clone(),
        label: "백그라운드 검증".to_string(),
        outcome: SyncOutcome {
            copied: 1,
            ..SyncOutcome::default()
        },
    })
    .expect("background event should enter the channel");

    // background executor 타이머는 결정적 시계 기준이라 실제 sleep으로는 진행되지 않는다.
    cx.cx
        .background_executor
        .advance_clock(Duration::from_millis(300));
    cx.run_until_parked();
    assert!(
        wake_observed.get(),
        "pending background events should notify the AppRoot without user input"
    );
    refresh(cx);

    cx.update(|_, app| {
        let status = view
            .read(app)
            .sync
            .status
            .get(&id)
            .cloned()
            .expect("timer notification should trigger render and consume the event");
        assert_eq!(status.summary, "복사 1건, 건너뜀 0건");
        assert!(!status.failed);
    });
}

#[gpui::test]
fn file_sync_run_button_saves_current_inputs_and_queues_selected_job(cx: &mut TestAppContext) {
    let fixture = crate::config::tests::IsolatedDataDir::new("ux008-run");
    let (source_path, target_path, _) = long_sync_paths(&fixture);
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = compact_root(ActivePanel::FileSync);
        root.sync.jobs = vec![SyncJob::default()];
        root.sync.selected_job = Some(0);
        root
    });

    resize_compact(cx);

    cx.update(|window, app| {
        let (name, source, target, exclude) = {
            let root = view.read(app);
            (
                root.sync.name_input.clone().expect("name input"),
                root.sync.source_input.clone().expect("source input"),
                root.sync.target_input.clone().expect("target input"),
                root.sync
                    .exclude_input
                    .clone()
                    .expect("exclude patterns input"),
            )
        };
        name.update(app, |state, cx| state.set_value("즉시 백업", window, cx));
        source.update(app, |state, cx| {
            state.set_value(source_path.clone(), window, cx)
        });
        target.update(app, |state, cx| {
            state.set_value(target_path.clone(), window, cx)
        });
        exclude.update(app, |state, cx| {
            state.set_value("  *.tmp  \n\n cache/** \n", window, cx)
        });
    });
    refresh(cx);
    reach_compact_control(cx, "file-sync-page", "sync-exclude-patterns-input");
    reach_compact_control(cx, "file-sync-page", "sync-run-one");
    click_debug_element(cx, "sync-run-one");

    cx.update(|_, app| {
        let root = view.read(app);
        let job = &root.sync.jobs[0];
        assert_eq!(job.name, "즉시 백업");
        assert_eq!(job.source, source_path);
        assert_eq!(job.target, target_path);
        assert_eq!(job.exclude_patterns, vec!["*.tmp", "cache/**"]);
        assert_eq!(
            root.sync
                .status
                .get(&job.id)
                .expect("queued status")
                .summary,
            "실행 요청됨 — 결과를 기다리는 중입니다."
        );
        let shared = root.sync.shared.lock().expect("sync shared state");
        assert_eq!(shared.jobs[0].source, job.source);
        assert_eq!(shared.jobs[0].target, job.target);
        assert_eq!(shared.run_now, vec![job.id.clone()]);
    });
}

/// 사용자 보고: 특정 창 너비에서 섹션마다 오른쪽 끝이 달랐다.
///
/// 좁은 창에서는 컨텐츠가 뷰포트보다 넓어 자연히 뷰포트 폭으로 잘리므로 문제가 드러나지
/// 않는다. 컨텐츠가 뷰포트보다 **좁아지는** 넓은 창까지 함께 확인해야 회귀를 잡는다.
#[gpui::test]
fn file_sync_sections_share_one_width_at_every_window_width(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (_view, cx) = cx.add_window_view(|_, _| {
        let mut root = test_app_root(ActivePanel::FileSync);
        root.sync.jobs = vec![SyncJob {
            name: "디스크백업".to_string(),
            source: r"D:\원본".to_string(),
            target: r"E:\대상".to_string(),
            ..SyncJob::default()
        }];
        root.sync.selected_job = Some(0);
        root
    });

    for width in [MIN_SUPPORTED_WINDOW_WIDTH, 994.0, 1280.0, 1600.0] {
        cx.simulate_resize(size(px(width), px(DEFAULT_WINDOW_HEIGHT)));
        refresh(cx);

        let viewport = cx
            .debug_bounds("file-sync-page")
            .expect("File Sync viewport should be rendered");
        let sections = [
            "file-sync-job-list-card",
            "file-sync-settings-card",
            "file-sync-failures-card",
            "file-sync-history-card",
        ]
        .map(|selector| {
            (
                selector,
                cx.debug_bounds(selector)
                    .unwrap_or_else(|| panic!("{selector} should be rendered at {width}px")),
            )
        });

        for (selector, bounds) in &sections {
            assert!(
                bounds.size.width >= viewport.size.width - px(24.0)
                    && bounds.size.width <= viewport.size.width,
                "{selector} should fill the viewport width at {width}px: \
                 viewport={viewport:?}, section={bounds:?}"
            );
        }

        let (first_selector, first) = &sections[0];
        for (selector, bounds) in &sections[1..] {
            assert!(
                (bounds.size.width - first.size.width).abs() <= px(1.0)
                    && (bounds.origin.x - first.origin.x).abs() <= px(1.0),
                "sections must not disagree on where the page ends at {width}px: \
                 {first_selector}={first:?}, {selector}={bounds:?}"
            );
        }
    }
}

/// 사이드바 스위치로 자동 동기화를 끄면 백그라운드가 스스로 돌지 않는다.
#[gpui::test]
fn sidebar_switch_turns_automatic_sync_off_and_on(cx: &mut TestAppContext) {
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = test_app_root(ActivePanel::Dashboard);
        root.sync.jobs = vec![SyncJob::default()];
        root.sync.selected_job = Some(0);
        // 이 테스트는 상태 전이만 본다. 토스트는 gpui-component `Root`가 필요해 띄울 수 없다.
        root.sync.notify_enabled = false;
        root
    });

    cx.simulate_resize(size(px(DEFAULT_WINDOW_WIDTH), px(DEFAULT_WINDOW_HEIGHT)));
    refresh(cx);

    cx.update(|_, app| {
        let root = view.read(app);
        assert!(root.sync.enabled, "기본값은 켜짐이다");
        assert!(
            root.sync
                .shared
                .lock()
                .expect("sync shared state")
                .auto_enabled
        );
    });

    click_debug_element(cx, "global-sync-switch");

    cx.update(|_, app| {
        let root = view.read(app);
        assert!(!root.sync.enabled, "스위치를 누르면 꺼져야 한다");
        assert!(
            !root
                .sync
                .shared
                .lock()
                .expect("sync shared state")
                .auto_enabled,
            "백그라운드가 보는 공유 상태까지 꺼져야 실제로 멈춘다"
        );
    });

    click_debug_element(cx, "global-sync-switch");
    cx.update(|_, app| {
        let root = view.read(app);
        assert!(root.sync.enabled);
        assert!(
            root.sync
                .shared
                .lock()
                .expect("sync shared state")
                .auto_enabled
        );
    });
}

/// 원본·대상을 바꾸면 이어서 시작할 지점을 버려야 한다.
#[gpui::test]
fn changing_the_folders_drops_the_resume_cursor(cx: &mut TestAppContext) {
    let fixture = crate::config::tests::IsolatedDataDir::new("ux008-apply");
    let (source, target, revised) = long_sync_paths(&fixture);
    initialize_components(cx);
    let (view, cx) = cx.add_window_view(|_, _| {
        let mut root = compact_root(ActivePanel::FileSync);
        root.sync.jobs = vec![SyncJob {
            source,
            target: target.clone(),
            ..SyncJob::default()
        }];
        root.sync.selected_job = Some(0);
        root.sync.notify_enabled = false;
        root
    });

    resize_compact(cx);

    let id = cx.update(|_, app| {
        let root = view.read(app);
        let id = root.sync.jobs[0].id.clone();
        root.sync
            .shared
            .lock()
            .expect("sync shared state")
            .cursors
            .insert(id.clone(), r"nested\file.txt".to_string());
        id
    });

    // 이름만 바꾸는 저장은 위치를 유지한다.
    cx.update(|window, app| {
        view.update(app, |root, cx| {
            let name = root.sync.name_input.clone().expect("name input");
            name.update(cx, |state, cx| state.set_value("이름만 변경", window, cx));
        });
    });
    refresh(cx);
    reach_compact_control(cx, "file-sync-page", "sync-job-paths-0");
    reach_compact_control(cx, "file-sync-page", "sync-apply-paths");
    click_debug_element(cx, "sync-apply-paths");
    cx.update(|_, app| {
        assert_eq!(view.read(app).sync.jobs[0].name, "이름만 변경");
        assert!(
            view.read(app)
                .sync
                .shared
                .lock()
                .expect("sync shared state")
                .cursors
                .contains_key(&id),
            "경로가 그대로면 이어서 시작 지점을 버릴 이유가 없다"
        );
    });

    // 원본 폴더를 바꾸면 버린다.
    cx.update(|window, app| {
        view.update(app, |root, cx| {
            let source = root.sync.source_input.clone().expect("source input");
            source.update(cx, |state, cx| state.set_value(revised.clone(), window, cx));
        });
    });
    refresh(cx);
    reach_compact_control(cx, "file-sync-page", "sync-apply-paths");
    click_debug_element(cx, "sync-apply-paths");

    cx.update(|_, app| {
        let root = view.read(app);
        assert_eq!(root.sync.jobs[0].source, revised);
        assert_eq!(root.sync.jobs[0].target, target);
        assert!(
            !root
                .sync
                .shared
                .lock()
                .expect("sync shared state")
                .cursors
                .contains_key(&id),
            "다른 폴더를 가리키는 커서로 이어서 돌면 새 원본의 앞부분을 통째로 건너뛴다"
        );
        assert!(root.sync.jobs[0].resume_cursor.is_none());
    });
}
