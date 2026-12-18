use super::*;
use gpui::AppContext;

#[gpui::test]
fn sidebar_rows_preserve_themed_border_in_both_states(cx: &mut TestAppContext) {
    initialize_components(cx);
    cx.update(|app| {
        let theme = app.theme();
        for (active, background) in [(false, theme.sidebar), (true, theme.sidebar_primary)] {
            let mut row = AppRoot::nav_row(theme, active);
            let style = row.style();
            assert_eq!(style.border_color, Some(theme.sidebar_border));
            let edges = &style.border_widths;
            for edge in [edges.top, edges.bottom, edges.left, edges.right] {
                assert_eq!(edge, Some(px(1.).into()));
            }
            assert_eq!(style.background, Some(background.into()));
        }
    });
}

#[gpui::test]
fn sidebar_compact_groups_keep_single_line_labels_and_navigation(cx: &mut TestAppContext) {
    use crate::app::state::ToolGroup;
    use ActivePanel::*;
    // Verify the rendered groups independently of ActivePanel::tool_group.
    let expected: &[(ToolGroup, &[ActivePanel])] = &[
        (ToolGroup::Files, &[FileSync, VirtualDisk]),
        (ToolGroup::Text, &[OpenSsl, Timestamp]),
        (ToolGroup::System, &[AdBlock, Services, ProcessMonitor]),
        (
            ToolGroup::Capture,
            &[ClipboardHistory, QuickLauncher, Screenshot],
        ),
    ];
    initialize_components(cx);
    let view = cx.new(|_| {
        let mut root = test_app_root(ActivePanel::Dashboard);
        root.sidebar_width = 200.0;
        root
    });
    let (_, cx) =
        cx.add_window_view(|window, cx| gpui_component::Root::new(view.clone(), window, cx));
    // GPUI's diagnostic API requires static selectors; intern this bounded test-only set once.
    let groups: Vec<_> = NAV_TOOL_GROUPS
        .iter()
        .map(|(group, title)| {
            (
                *group,
                Box::leak(format!("nav-group-{title}").into_boxed_str()) as &'static str,
            )
        })
        .collect();
    let selectors: HashMap<_, _> = NAV_TOOLS
        .iter()
        .map(|(_, label, _)| {
            (
                *label,
                (
                    Box::leak(format!("nav-item-{label}").into_boxed_str()) as &'static str,
                    Box::leak(format!("nav-label-{label}").into_boxed_str()) as &'static str,
                ),
            )
        })
        .collect();
    for width in [MIN_SUPPORTED_WINDOW_WIDTH, DEFAULT_WINDOW_WIDTH] {
        cx.simulate_resize(size(px(width), px(DEFAULT_WINDOW_HEIGHT)));
        refresh(cx);
        let mut seen = HashSet::new();
        for (group, group_selector) in &groups {
            let (_, members) = expected.iter().find(|(id, _)| id == group).unwrap();
            let items: Vec<_> = NAV_TOOLS
                .iter()
                .filter(|(panel, _, _)| members.contains(panel))
                .collect();
            if items.is_empty() {
                assert!(cx.debug_bounds(group_selector).is_none());
                continue;
            }
            let group_bounds = cx.debug_bounds(group_selector).unwrap();
            for (panel, label, _) in items {
                assert!(seen.insert(*panel as usize), "duplicate tool: {label}");
                let (row_selector, label_selector) = selectors[label];
                let row = cx.debug_bounds(row_selector).unwrap();
                let text = cx.debug_bounds(label_selector).unwrap();
                assert_eq!(row.size.height, px(32.0), "compact row: {label}");
                assert!(text.size.height <= px(24.0), "single-line label: {label}");
                assert!(text.size.width >= px(150.0), "readable label: {label}");
                // text_sm is 14px at the default 16px rem size. Measure glyphs,
                // not only the label box, so clipped single-line names fail too.
                let glyph_width = cx.update(|window, _| {
                    window
                        .text_system()
                        .shape_line(
                            (*label).into(),
                            px(14.0),
                            &[gpui::TextRun {
                                len: label.len(),
                                font: window.text_style().font(),
                                color: window.text_style().color,
                                background_color: None,
                                underline: None,
                                strikethrough: None,
                            }],
                            None,
                        )
                        .width
                });
                assert!(
                    glyph_width <= text.size.width,
                    "label glyphs must fit without clipping: {label}: {glyph_width:?} > {:?}",
                    text.size.width
                );
                assert!(row.origin.x >= group_bounds.origin.x);
                assert!(row.right() <= group_bounds.right());
                assert!(row.origin.y >= group_bounds.origin.y, "group top: {label}");
                assert!(
                    row.bottom() <= group_bounds.bottom(),
                    "group bottom: {label}"
                );
                assert!(text.right() <= row.right());
            }
        }
        assert_eq!(
            seen.len(),
            NAV_TOOLS.len(),
            "every tool must have one group"
        );
        let overflow = cx.update(|_, app| view.read(app).sidebar_scroll_handle.max_offset().y);
        assert!(
            overflow < px(400.0),
            "default-height menu must stay compact: {overflow:?}"
        );
    }
    click_debug_element(cx, "nav-item-OpenSSL 암복호화");
    assert_eq!(
        view.read_with(cx, |root, _| root.active_panel),
        ActivePanel::OpenSsl
    );
    cx.update(|_, app| {
        let handle = &view.read(app).sidebar_scroll_handle;
        handle.set_offset(point(px(0.0), -handle.max_offset().y));
    });
    refresh(cx);
    #[cfg(target_os = "windows")]
    {
        click_debug_element(cx, "nav-item-스크린샷");
        assert_eq!(
            view.read_with(cx, |root, _| root.active_panel),
            ActivePanel::Screenshot
        );
    }
    click_debug_element(cx, "nav-item-설정");
    assert_eq!(
        view.read_with(cx, |root, _| root.active_panel),
        ActivePanel::Settings
    );
}

#[gpui::test]
fn sidebar_drag_survives_settings_save_and_reopen(cx: &mut TestAppContext) {
    use crate::config::{load_config, tests::IsolatedDataDir, update_config};

    let _fixture = IsolatedDataDir::new("sidebar-save-reopen");
    let saved = || load_config().unwrap().unwrap();
    update_config(|cfg| cfg.sidebar_width = 240.).unwrap();
    initialize_components(cx);
    fn open(
        cx: &mut TestAppContext,
    ) -> (
        gpui::Entity<gpui_component::Root>,
        &mut gpui::VisualTestContext,
    ) {
        let width = load_config().unwrap().unwrap().sidebar_width;
        cx.add_window_view(move |window, cx| {
            let mut root = test_app_root(ActivePanel::Settings);
            root.sidebar_width = width;
            root.sync.external_side_effects_enabled = true;
            root.scan_interval_secs = 37; // Distinguishes a Save click from a no-op.
            let view = cx.new(|_| root);
            gpui_component::Root::new(view, window, cx)
        })
    }
    let (first_root, first) = open(cx);
    let sidebar =
        |cx: &mut gpui::VisualTestContext| cx.debug_bounds("sidebar-pane").unwrap().size.width;
    let initial = sidebar(first);
    let content = first.debug_bounds("content-pane").unwrap();
    let start = point(content.left() - px(2.), content.center().y);
    drag_divider(first, start, point(start.x + px(75.), start.y));
    let adjusted = sidebar(first);
    assert!(
        adjusted > initial + px(50.) && adjusted < px(359.),
        "{initial:?} -> {adjusted:?}"
    );
    assert!((px(saved().sidebar_width) - adjusted).abs() <= px(1.));
    assert_ne!(saved().scan_interval_secs, 37);
    click_debug_element(first, "save-settings");
    assert_eq!(saved().scan_interval_secs, 37);
    assert!(
        (px(saved().sidebar_width) - adjusted).abs() <= px(1.),
        "full save restored {} instead of {adjusted:?}",
        saved().sidebar_width
    );
    first.update(|window, _| window.remove_window());
    drop(first_root);
    let (_, reopened) = open(cx);
    let restored = sidebar(reopened);
    assert!(
        (restored - adjusted).abs() <= px(1.),
        "{adjusted:?} -> {restored:?}"
    );
}
