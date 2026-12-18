[CmdletBinding()]
param(
    [switch]$PrepareDesktopHandoff
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version 2.0

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))
$packageName = "gpui-convenience-tools"
$visualTests = @(
    "compact_dashboard_tiles_activity_and_last_menu",
    "compact_settings_long_paths_and_save_round_trip",
    "screenshot_compact_three_monitor_buttons_clear_capture_actions",
    "screenshot_default_window_preview_visible_with_many_monitors",
    "screenshot_gdi_owned_memory_source_capture_and_cleanup",
    "screenshot_global_save_and_navigation_preserve_only_preferences",
    "screenshot_gpui_monitor_changes_latch_block_capture_and_autosave_until_reselected",
    "screenshot_selection_snapshot_defers_crop_and_busy_reset_is_ignored",
    "screenshot_gpui_drag_crop_copy_and_clear_use_only_mock_clipboard",
    "screenshot_gpui_settings_restore_without_image_history",
    "screenshot_gpui_png_dialog_cancel_save_unique_and_failure_stay_isolated",
    "screenshot_gpui_empty_drag_does_not_silently_export_whole_image",
    "screenshot_gpui_preview_scales_and_minimum_window_scroll_reaches_exports",
    "screenshot_validation_requires_both_explicit_absolute_paths",
    "screenshot_validation_rejects_escape_directory_wrong_format_and_size",
    "screenshot_validation_png_limits_precede_pixel_allocation_and_crop_is_immutable",
    "screenshot_validation_gpui_seeds_preview_without_autosave_then_crops_synthetic",
    "screenshot_validation_gpui_invalid_seed_keeps_preview_selection_and_settings",
    "screenshot_config_updates_preserve_other_fields_and_legacy_loads",
    "screenshot_config_has_private_compatible_defaults",
    "screenshot_png_roundtrip_and_crop_preserve_original_pixels",
    "screenshot_dimensions_and_crop_edges_fail_closed",
    "screenshot_preview_letterbox_reverse_drag_scale_and_clamp",
    "screenshot_preview_rejects_empty_nonfinite_and_letterbox_points",
    "screenshot_monitor_union_preserves_negative_origins_and_different_sizes",
    "screenshot_png_save_creates_unique_names_without_overwrite_and_handles_failure",
    "screenshot_failed_write_removes_only_its_new_partial_file",
    "screenshot_failed_partial_cleanup_is_reported_not_hidden",
    "screenshot_monitor_primary_change_and_disconnect_require_reselection",
    "screenshot_monitor_legacy_ambiguous_and_layout_changes_fail_closed",
    "mock_settings_actions_do_not_write_without_side_effects",
    "launcher_gpui_register_search_select_script_cancel_edit_delete",
    "launcher_gpui_hotkey_event_only_navigates_and_restores_without_panel_entry",
    "launcher_gpui_settings_persist_and_transient_inputs_do_not",
    "launcher_gpui_page_bounds_scroll_and_trust_invalidation",
    "launcher_gpui_registered_rows_keep_names_and_paths_separate",
    "launcher_gpui_native_path_results_select_cancel_and_fail_without_side_effects",
    "launcher_gpui_sidebar_navigation_and_background_tick_without_panel_entry",
    "launcher_drive_roots_allow_folder_registration_and_execution_plan",
    "launcher_script_requires_explicit_confirmation_and_fixed_file_interpreter",
    "launcher_script_fixture_runs_only_after_confirmation_or_reports_policy_block",
    "launcher_runs_only_its_harmless_fixture_with_literal_arguments",
    "launcher_os_hotkey_default_register_or_conflict",
    "launcher_os_hotkey_alternative_register_or_conflict",
    "launcher_os_hotkey_register_conflict_release",
    "launcher_os_hotkey_owned_queue_message_emits_activated",
    "clipboard_ui_opt_in_poll_throttle_and_type_policy",
    "clipboard_ui_search_select_copy_pin_delete_and_clear",
    "clipboard_ui_png_recopy_and_missing_file_failure",
    "clipboard_ui_policy_validation_retention_and_restart_store",
    "clipboard_ui_corruption_blocks_capture_and_requires_clear_confirmation",
    "clipboard_ui_widths_and_scrolling_preserve_controls",
    "clipboard_ui_sensitive_marker_and_unavailable_probe_fail_closed",
    "clipboard_ui_settings_autosave_preserve_other_fields_and_rehydrate",
    "clipboard_ui_background_single_flight_keeps_ui_available",
    "clipboard_ui_expired_recopy_persists_prune_and_removes_owned_png",
    "clipboard_ui_recopy_then_clear_baselines_current_sequence",
    "clipboard_ui_first_history_row_visible_at_default_window",
    "process_monitor_selection_confirmation_cancel_and_guarded_failure",
    "process_monitor_same_name_rows_wrap_copy_and_cancel_at_minimum",
    "process_monitor_preview_keeps_static_blocked_rows_and_user_interval",
    "log_detail_compact_rows_scroll_to_end_and_copy_separate_values",
    "log_detail_keeps_clicked_snapshot_after_retention_and_empty_refresh",
    "process_monitor_sort_interval_search_and_transient_state",
    "process_monitor_preferences_save_and_reopen_without_search_or_snapshot",
    "process_monitor_background_results_and_identity_changes_cancel_confirmation",
    "process_monitor_width_columns_and_overflow_scroll",
    "timestamp_buttons_convert_both_directions_and_report_invalid_input",
    "timestamp_zone_autosaves_restores_and_inputs_fit_supported_sizes",
    "openssl_buttons_transform_validate_and_clear_text",
    "openssl_settings_autosave_and_rehydrate_inputs",
    "openssl_page_contains_inputs_and_scrolls_at_supported_sizes",
    "ad_block_split_fills_default_and_minimum_supported_width",
    "ad_block_compact_switches_panels_and_keeps_controls_reachable",
    "ad_block_cards_contain_long_content_at_supported_widths",
    "split_panels_keep_settings_pane_usable_at_default_width",
    "service_rows_keep_names_readable_at_supported_window_widths",
    "service_viewport_keeps_scroll_local_at_supported_sizes",
    "service_split_drag_survives_full_save_and_reopen",
    "service_actions_block_by_permission_and_status",
    "service_actions_allow_commands_confirm_once_and_cancel",
    "service_delete_rechecks_live_state_and_permission",
    "service_refresh_recovers_without_render_time_queries",
    "auto_start_unknown_retries_then_only_allowed_actions_run_once",
    "auto_start_disabled_delete_requires_confirmation_and_cancel_calls_nothing",
    "auto_start_standard_user_cannot_register_or_delete",
    "sidebar_divider_drag_resizes_navigation_and_content",
    "sidebar_drag_survives_settings_save_and_reopen",
    "sidebar_compact_groups_keep_single_line_labels_and_navigation",
    "sidebar_rows_preserve_themed_border_in_both_states",
    "sidebar_wheel_scroll_reaches_last_navigation_item",
    "rendered_switch_toggles_in_light_dark_and_missing_switch_token_theme",
    "file_sync_unified_page_uses_full_width_and_scrolls_to_last_record",
    "file_sync_exclude_patterns_editor_is_multiline_and_contained",
    "file_sync_browse_exposes_hidden_folders_and_saves_selected_exclusions",
    "file_sync_link_mode_choices_update_the_selected_job",
    "file_sync_source_edit_invalidates_old_exclusion_selection",
    "file_sync_run_button_saves_current_inputs_and_queues_selected_job",
    "file_sync_status_bar_stays_visible_at_compact_height_while_running",
    "file_sync_stop_button_requests_cancellation_and_clears_pending_queue",
    "file_sync_renders_recent_history_with_result_counts_and_duration",
    "file_sync_watch_mode_toggle_updates_selected_job",
    "file_sync_watch_fallback_downgrades_and_logs",
    "sync_failures_log_one_summary_line_instead_of_one_entry_per_file",
    "background_sync_event_wakes_render_without_additional_user_input",
    "file_sync_sections_share_one_width_at_every_window_width",
    "sidebar_switch_turns_automatic_sync_off_and_on",
    "changing_the_folders_drops_the_resume_cursor",
    "settings_page_keeps_user_config_actions_inside_the_card",
    "virtual_disk_panel_registers_navigation_and_renders_read_only_shell",
    "virtual_disk_panel_explains_unsupported_partition_state",
    "virtual_disk_panel_renders_loaded_hidden_entries_and_selects_all_with_ctrl_a",
    "virtual_disk_directory_row_double_click_enters_directory_and_refreshes_entries",
    "virtual_disk_folder_tree_navigates_nested_paths_without_repeated_list_clicks",
    "virtual_disk_explorer_keeps_tree_and_file_list_inside_workspace",
    "virtual_disk_workspace_scrolls_columns_together_without_resizing_saved_layout",
    "virtual_disk_workspace_prioritizes_files_at_all_supported_sizes",
    "virtual_disk_workspace_returns_to_setup_without_losing_selection",
    "virtual_disk_workspace_error_and_copy_details_remain_accessible",
    "virtual_disk_workspace_keeps_stop_visible_with_long_error_while_copying",
    "virtual_disk_layout_controls_update_and_reset_readable_column_widths",
    "virtual_disk_tree_width_setting_is_clamped_and_persisted",
    "virtual_disk_panel_renders_copy_progress_and_issue_summary",
    "virtual_disk_panel_dispatches_explorer_shortcuts_when_directory_is_focused"
)

function Invoke-CheckedCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Executable,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    Write-Host ""
    Write-Host ("> {0} {1}" -f $Executable, ($Arguments -join " "))
    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw ("Command failed with exit code {0}: {1} {2}" -f
            $LASTEXITCODE, $Executable, ($Arguments -join " "))
    }
}

Push-Location $repoRoot
try {
    Write-Host "Surface policy: IDE-safe verification only."
    Write-Host "Computer Use is not initialized or retried by this script."

    Invoke-CheckedCommand -Executable "pwsh" -Arguments @(
        "-NoProfile", "-File", (Join-Path $repoRoot "scripts\Assert-ProjectDocs.ps1")
    )

    Invoke-CheckedCommand -Executable "pwsh" -Arguments @(
        "-NoProfile", "-File", (Join-Path $repoRoot "scripts\Assert-ProjectStructure.ps1")
    )

    $visualHarnessPath = Join-Path $repoRoot "scripts\Invoke-ClaudeVisualCheck.ps1"
    $tokens = $null
    $parseErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile(
        $visualHarnessPath, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors.Count -gt 0) {
        throw ("Visual harness syntax errors: " + (($parseErrors | ForEach-Object Message) -join "; "))
    }
    Write-Host "VISUAL_HARNESS_SYNTAX_VERIFIED"
    Invoke-CheckedCommand -Executable "pwsh" -Arguments @(
        "-NoProfile", "-File", (Join-Path $repoRoot "scripts\visual-validation\Test-DesktopInputState.ps1")
    )
    Invoke-CheckedCommand -Executable "pwsh" -Arguments @(
        "-NoProfile", "-File", (Join-Path $repoRoot "scripts\visual-validation\Test-ScreenshotSeed.ps1")
    )

    Invoke-CheckedCommand -Executable "cargo" -Arguments @(
        "check", "-p", $packageName
    )

    Write-Host ""
    Write-Host ("> cargo test -p {0} -- --list" -f $packageName)
    $testListOutput = @(& cargo test -p $packageName -- --list)
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to enumerate the package test list."
    }

    # 테스트가 어느 모듈에 있든 이름으로 찾는다. 모듈 경로를 고정하면 테스트 파일을
    # 책임 단위로 분할할 때마다 이 목록이 함께 깨진다.
    foreach ($testName in $visualTests) {
        $testMatches = @($testListOutput | Where-Object {
            $_ -match ("(^|::){0}: test$" -f [Regex]::Escape($testName))
        })
        if ($testMatches.Count -ne 1) {
            throw ("Expected exactly one listed GPUI test named {0}; found {1}." -f
                $testName, $testMatches.Count)
        }
    }
    Write-Host ("Validated {0} required GPUI test names." -f $visualTests.Count)

    foreach ($testName in $visualTests) {
        Invoke-CheckedCommand -Executable "cargo" -Arguments @(
            "test", "-p", $packageName, $testName, "--", "--nocapture"
        )
    }

    Invoke-CheckedCommand -Executable "cargo" -Arguments @(
        "test", "--all-targets", "--all-features"
    )

    if (-not $PrepareDesktopHandoff) {
        Write-Host ""
        Write-Host "IDE_VERIFIED"
        Write-Host "DESKTOP_PENDING"
        Write-Host "Real-screen verification: on Windows Claude Code (CLAUDE_LOCAL) run"
        Write-Host "  scripts\Invoke-ClaudeVisualCheck.ps1 -Action Start"
        Write-Host "Otherwise run the VS Code task 'GPUI: Prepare ChatGPT desktop handoff'."
        exit 0
    }

    Invoke-CheckedCommand -Executable "cargo" -Arguments @(
        "build", "-p", $packageName, "--release"
    )

    $releaseBinary = Join-Path $repoRoot "target\release\gpui-convenience-tools.exe"
    if (-not (Test-Path -LiteralPath $releaseBinary -PathType Leaf)) {
        throw "Release binary was not produced: $releaseBinary"
    }

    $commit = (& git rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to read the current Git commit."
    }

    $statusLines = @(& git status --porcelain=v1 --untracked-files=all)
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to read the working tree status."
    }

    $binaryHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $releaseBinary).Hash.ToLowerInvariant()
    $artifactDirectory = Join-Path $repoRoot ("target\visual-validation\builds\" + $binaryHash)
    New-Item -ItemType Directory -Path $artifactDirectory -Force | Out-Null

    $artifactBinary = Join-Path $artifactDirectory "gpui-convenience-tools.exe"
    Copy-Item -LiteralPath $releaseBinary -Destination $artifactBinary -Force

    $artifactHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $artifactBinary).Hash.ToLowerInvariant()
    if ($artifactHash -ne $binaryHash) {
        throw "Copied validation binary hash does not match the release binary."
    }

    $manifestDirectory = Join-Path $repoRoot "target\visual-validation"
    $manifestPath = Join-Path $manifestDirectory "handoff.json"
    $artifactItem = Get-Item -LiteralPath $artifactBinary
    $changedPaths = @($statusLines | ForEach-Object {
        if ($_.Length -gt 3) { $_.Substring(3) } else { $_ }
    })

    $manifest = [ordered]@{
        schemaVersion = 1
        state = "DESKTOP_PENDING"
        preparedAtUtc = [DateTime]::UtcNow.ToString("o")
        source = [ordered]@{
            commit = $commit
            workingTreeDirty = ($statusLines.Count -gt 0)
            changedPaths = $changedPaths
        }
        ideVerification = [ordered]@{
            state = "IDE_VERIFIED"
            computerUseAttempted = $false
            visualTests = $visualTests
            fullCommand = "cargo test --all-targets --all-features"
        }
        build = [ordered]@{
            path = $artifactItem.FullName
            sha256 = $artifactHash
            sizeBytes = $artifactItem.Length
            lastWriteTimeUtc = $artifactItem.LastWriteTimeUtc.ToString("o")
        }
        desktop = [ordered]@{
            requiredSurface = "Windows ChatGPT desktop Work or Codex"
            startScript = (Join-Path $repoRoot "scripts\Start-DesktopVisualValidation.ps1")
            stopScript = (Join-Path $repoRoot "scripts\Stop-DesktopVisualValidation.ps1")
            lastSession = (Join-Path $repoRoot "target\visual-validation\last-session.json")
            policy = (Join-Path $repoRoot "docs\DEVELOPMENT_GUIDE.md")
            state = "DESKTOP_PENDING"
        }
    }

    $manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

    Write-Host ""
    Write-Host "IDE_VERIFIED"
    Write-Host "DESKTOP_PENDING"
    Write-Host ("Manifest: {0}" -f $manifestPath)
    Write-Host ("Binary:   {0}" -f $artifactBinary)
    Write-Host ("SHA256:   {0}" -f $artifactHash)
}
finally {
    Pop-Location
}
