package com.x70.root.ui

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.x70.root.resources.*
import com.x70.root.runner.DeviceInfo
import com.x70.root.runner.ExploitRunner
import com.x70.root.runner.LeakModeOption
import com.x70.root.runner.RunModeOption
import com.x70.root.runner.RunOptions
import com.x70.root.runner.RunPhase
import com.x70.root.runner.RunStage
import io.github.suqi8.coui.kmp.basic.BasicComponent
import io.github.suqi8.coui.kmp.basic.Card
import io.github.suqi8.coui.kmp.basic.CardListGroup
import io.github.suqi8.coui.kmp.basic.Icon
import io.github.suqi8.coui.kmp.basic.Text
import io.github.suqi8.coui.kmp.basic.TopTips
import io.github.suqi8.coui.kmp.icon.COUIIcons
import io.github.suqi8.coui.kmp.icon.extended.Info
import io.github.suqi8.coui.kmp.icon.extended.Settings
import io.github.suqi8.coui.kmp.preference.ArrowPreference
import io.github.suqi8.coui.kmp.preference.ButtonPreference
import io.github.suqi8.coui.kmp.preference.InputPreference
import io.github.suqi8.coui.kmp.preference.OverlayDropdownPreference
import io.github.suqi8.coui.kmp.preference.PagerFooterPreference
import io.github.suqi8.coui.kmp.preference.PreferenceCategory
import io.github.suqi8.coui.kmp.preference.StepperPreference
import io.github.suqi8.coui.kmp.theme.COUITheme
import org.jetbrains.compose.resources.stringResource

@Stable
internal class MainSettings(device: DeviceInfo) {
    var profileIndex by mutableIntStateOf(if (device.suggestedProfileId == "125") 1 else 0)
    var symsIndex by mutableIntStateOf(if (device.suggestedProfileId == "125") 1 else 0)
    var leakModeIndex by mutableIntStateOf(0)
    var runModeIndex by mutableIntStateOf(0)
    var cpu by mutableIntStateOf(0)
    var sprayText by mutableStateOf("4096")
    var spreadText by mutableStateOf("300")
    var slideText by mutableStateOf("")
}

private fun isValidSlideHex(input: String): Boolean {
    val value = input.trim().removePrefix("0x").removePrefix("0X")
    return value.isNotEmpty() && value.length <= 16 && value.all { it in '0'..'9' || it in 'a'..'f' || it in 'A'..'F' }
}

@Composable
internal fun MainPage(
    runner: ExploitRunner,
    settings: MainSettings,
    onOpenLog: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val shizuku by runner.shizukuStatus.collectAsState()
    val run by runner.runStatus.collectAsState()
    val logs by runner.logs.collectAsState()
    val assets by runner.assetStatus.collectAsState()
    val device = runner.deviceInfo
    val colors = COUITheme.colorScheme

    LaunchedEffect(runner) {
        runner.refreshAssets()
        runner.refreshShizuku()
    }

    val running = run.phase == RunPhase.Running

    val shizukuIdentity = shizuku.serviceIdentity
    val shizukuSummary = when {
        !shizuku.binderAlive -> stringResource(Res.string.shizuku_summary_not_running)
        shizuku.preV11 -> stringResource(Res.string.shizuku_summary_pre_v11)
        !shizuku.permissionGranted -> stringResource(Res.string.shizuku_summary_no_permission)
        shizukuIdentity != null -> stringResource(Res.string.shizuku_summary_connected_identity, shizukuIdentity)
        shizuku.serverUid >= 0 -> stringResource(Res.string.shizuku_summary_connected_uid, shizuku.serverUid)
        else -> stringResource(Res.string.shizuku_summary_connected)
    }
    val shizukuBadge = when {
        !shizuku.binderAlive -> stringResource(Res.string.shizuku_badge_offline)
        shizuku.permissionGranted -> stringResource(Res.string.shizuku_badge_granted)
        else -> stringResource(Res.string.shizuku_badge_denied)
    }
    val shizukuBadgeColor = when {
        !shizuku.binderAlive -> colors.labelTertiary
        shizuku.permissionGranted -> colors.labelSecondary
        else -> colors.error
    }

    val deviceTitle = "${device.manufacturer} ${device.model}".trim().ifBlank { "Android" }
    val deviceSummary = listOf(
        stringResource(Res.string.device_android, device.release.ifBlank { "-" }, device.sdk),
        device.display.ifBlank { "-" },
        stringResource(Res.string.device_kernel, device.kernel.ifBlank { "-" }),
    ).joinToString("\n")

    val leakModeSummary = when (settings.leakModeIndex) {
        0 -> stringResource(Res.string.leak_mode_summary_auto)
        1 -> stringResource(Res.string.leak_mode_summary_uhid)
        else -> stringResource(Res.string.leak_mode_summary_trace)
    }
    val runModeSummary = when (settings.runModeIndex) {
        0 -> stringResource(Res.string.run_mode_summary_full)
        1 -> stringResource(Res.string.run_mode_summary_leak_only)
        else -> stringResource(Res.string.run_mode_summary_patch_only)
    }

    val spray = settings.sprayText.trim().toIntOrNull()
    val spreadMs = settings.spreadText.trim().toIntOrNull()
    val sprayError = if (spray == null || spray <= 0) stringResource(Res.string.spray_error) else ""
    val spreadError = if (spreadMs == null || spreadMs < 0) stringResource(Res.string.spread_error) else ""
    val slideError = if (settings.slideText.isNotBlank() && !isValidSlideHex(settings.slideText)) {
        stringResource(Res.string.slide_error)
    } else {
        ""
    }

    val runMode = RunModeOption.entries[settings.runModeIndex]
    val assetError = when {
        !assets.hasBinary || !assets.hasProfiles || !assets.hasSyms -> stringResource(Res.string.validation_missing_assets)
        runMode != RunModeOption.LeakOnly && !assets.hasKsuKo -> stringResource(Res.string.validation_missing_ksu_ko)
        runMode == RunModeOption.Full && !assets.hasKsud -> stringResource(Res.string.validation_missing_ksud)
        else -> null
    }

    val blocking = when {
        !shizuku.binderAlive || shizuku.preV11 -> stringResource(Res.string.run_summary_need_shizuku)
        !shizuku.permissionGranted -> stringResource(Res.string.run_summary_need_permission)
        assetError != null -> assetError
        sprayError.isNotEmpty() -> sprayError
        spreadError.isNotEmpty() -> spreadError
        slideError.isNotEmpty() -> slideError
        else -> null
    }

    val runSummary = when {
        run.phase == RunPhase.Running -> when (run.stage) {
            RunStage.Preparing -> stringResource(Res.string.run_summary_stage_preparing)
            RunStage.Connecting -> stringResource(Res.string.run_summary_stage_connecting)
            RunStage.Pushing -> stringResource(Res.string.run_summary_stage_pushing)
            RunStage.Running, null -> stringResource(Res.string.run_summary_stage_running)
        }
        blocking != null -> blocking
        run.phase == RunPhase.Succeeded -> stringResource(Res.string.run_summary_succeeded, run.exitCode ?: 0)
        run.phase == RunPhase.Failed -> {
            val error = run.error
            if (error != null) {
                stringResource(Res.string.run_summary_failed_error, error)
            } else {
                stringResource(Res.string.run_summary_failed, run.exitCode ?: -1)
            }
        }
        run.phase == RunPhase.Stopped -> stringResource(Res.string.run_summary_stopped)
        else -> stringResource(Res.string.run_summary_idle)
    }

    val onRunClick: () -> Unit = {
        if (running) {
            runner.stop()
        } else if (blocking == null) {
            runner.start(
                RunOptions(
                    profileId = if (settings.profileIndex == 1) "125" else "112",
                    symsId = if (settings.symsIndex == 1) "125" else "112",
                    leakMode = LeakModeOption.entries[settings.leakModeIndex],
                    runMode = RunModeOption.entries[settings.runModeIndex],
                    cpu = settings.cpu,
                    spray = spray ?: 4096,
                    spreadMs = spreadMs ?: 300,
                    slideHex = settings.slideText.trim(),
                ),
            )
        }
    }

    val showBinaryTip = !assets.hasBinary
    val showShizukuTip = assets.hasBinary && !shizuku.binderAlive
    val showPermissionTip = assets.hasBinary && shizuku.binderAlive && !shizuku.preV11 && !shizuku.permissionGranted

    CouiPage(
        title = stringResource(Res.string.app_name),
        modifier = modifier,
        wide = isWideWindow(),
    ) {
        if (showBinaryTip) {
            item(key = "tip_binary") {
                TopTips(
                    text = stringResource(Res.string.tip_missing_binary_text),
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(bottom = 16.dp),
                    title = stringResource(Res.string.tip_missing_binary_title),
                    startIcon = {
                        Icon(
                            imageVector = COUIIcons.Info,
                            contentDescription = null,
                            modifier = Modifier.size(24.dp),
                            tint = COUITheme.colorScheme.tips,
                        )
                    },
                )
            }
        } else if (showShizukuTip) {
            item(key = "tip_shizuku") {
                TopTips(
                    text = stringResource(Res.string.tip_shizuku_text),
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(bottom = 16.dp),
                    title = stringResource(Res.string.tip_shizuku_title),
                    startIcon = {
                        Icon(
                            imageVector = COUIIcons.Info,
                            contentDescription = null,
                            modifier = Modifier.size(24.dp),
                            tint = COUITheme.colorScheme.tips,
                        )
                    },
                    actionText = stringResource(Res.string.tip_action_open),
                    onAction = { runner.openShizukuApp() },
                )
            }
        } else if (showPermissionTip) {
            item(key = "tip_permission") {
                TopTips(
                    text = stringResource(Res.string.tip_permission_text),
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(bottom = 16.dp),
                    title = stringResource(Res.string.tip_permission_title),
                    startIcon = {
                        Icon(
                            imageVector = COUIIcons.Info,
                            contentDescription = null,
                            modifier = Modifier.size(24.dp),
                            tint = COUITheme.colorScheme.tips,
                        )
                    },
                    actionText = stringResource(Res.string.tip_action_grant),
                    onAction = { runner.requestShizukuPermission() },
                )
            }
        }

        item(key = "environment") {
            PreferenceCategory(title = stringResource(Res.string.section_environment))
            Card(modifier = Modifier.padding(horizontal = 16.dp).padding(bottom = 16.dp)) {
                CardListGroup {
                    item(key = "shizuku") {
                        BasicComponent(
                            title = stringResource(Res.string.shizuku_title),
                            summary = shizukuSummary,
                            startAction = {
                                Icon(
                                    imageVector = COUIIcons.Settings,
                                    contentDescription = null,
                                    modifier = Modifier.size(24.dp),
                                    tint = colors.primary,
                                )
                            },
                            endActions = {
                                Text(
                                    text = shizukuBadge,
                                    style = COUITheme.textStyles.bodyS,
                                    color = shizukuBadgeColor,
                                )
                            },
                            onClick = {
                                when {
                                    !shizuku.binderAlive || shizuku.preV11 -> runner.openShizukuApp()
                                    !shizuku.permissionGranted -> runner.requestShizukuPermission()
                                    else -> runner.refreshShizuku()
                                }
                            },
                        )
                    }
                    item(key = "open_shizuku") {
                        ArrowPreference(
                            title = stringResource(Res.string.open_shizuku_title),
                            summary = stringResource(Res.string.open_shizuku_summary),
                            onClick = { runner.openShizukuApp() },
                        )
                    }
                    item(key = "device") {
                        BasicComponent(
                            title = deviceTitle,
                            summary = deviceSummary,
                        )
                    }
                }
            }
        }

        item(key = "config") {
            PreferenceCategory(title = stringResource(Res.string.section_config))
            Card(modifier = Modifier.padding(horizontal = 16.dp).padding(bottom = 16.dp)) {
                CardListGroup {
                    item(key = "profile") {
                        OverlayDropdownPreference(
                            title = stringResource(Res.string.profile_title),
                            summary = stringResource(Res.string.profile_summary),
                            items = listOf(
                                stringResource(Res.string.profile_112),
                                stringResource(Res.string.profile_125),
                            ),
                            selectedIndex = settings.profileIndex,
                            enabled = !running,
                            onSelectedIndexChange = {
                                settings.profileIndex = it
                                settings.symsIndex = it
                            },
                        )
                    }
                    item(key = "syms") {
                        OverlayDropdownPreference(
                            title = stringResource(Res.string.syms_title),
                            summary = stringResource(Res.string.syms_summary),
                            items = listOf(
                                stringResource(Res.string.syms_112),
                                stringResource(Res.string.syms_125),
                            ),
                            selectedIndex = settings.symsIndex,
                            enabled = !running,
                            onSelectedIndexChange = { settings.symsIndex = it },
                        )
                    }
                }
            }
        }

        item(key = "options") {
            PreferenceCategory(title = stringResource(Res.string.section_options))
            Card(modifier = Modifier.padding(horizontal = 16.dp).padding(bottom = 16.dp)) {
                CardListGroup {
                    item(key = "leak_mode") {
                        OverlayDropdownPreference(
                            title = stringResource(Res.string.leak_mode_title),
                            summary = leakModeSummary,
                            items = listOf(
                                stringResource(Res.string.leak_mode_auto),
                                stringResource(Res.string.leak_mode_uhid),
                                stringResource(Res.string.leak_mode_trace),
                            ),
                            selectedIndex = settings.leakModeIndex,
                            enabled = !running,
                            onSelectedIndexChange = { settings.leakModeIndex = it },
                        )
                    }
                    item(key = "run_mode") {
                        OverlayDropdownPreference(
                            title = stringResource(Res.string.run_mode_title),
                            summary = runModeSummary,
                            items = listOf(
                                stringResource(Res.string.run_mode_full),
                                stringResource(Res.string.run_mode_leak_only),
                                stringResource(Res.string.run_mode_patch_only),
                            ),
                            selectedIndex = settings.runModeIndex,
                            enabled = !running,
                            onSelectedIndexChange = { settings.runModeIndex = it },
                        )
                    }
                    item(key = "cpu") {
                        StepperPreference(
                            value = settings.cpu,
                            onValueChange = { settings.cpu = it },
                            title = stringResource(Res.string.cpu_title),
                            summary = stringResource(Res.string.cpu_summary),
                            minValue = 0,
                            maxValue = 7,
                            enabled = !running,
                        )
                    }
                    item(key = "spray") {
                        InputPreference(
                            value = settings.sprayText,
                            onValueChange = { settings.sprayText = it.filter { ch -> ch.isDigit() }.take(7) },
                            title = stringResource(Res.string.spray_title),
                            hint = stringResource(Res.string.spray_hint),
                            enabled = !running,
                            errorMessage = sprayError,
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        )
                    }
                    item(key = "spread") {
                        InputPreference(
                            value = settings.spreadText,
                            onValueChange = { settings.spreadText = it.filter { ch -> ch.isDigit() }.take(5) },
                            title = stringResource(Res.string.spread_title),
                            hint = stringResource(Res.string.spread_hint),
                            enabled = !running,
                            errorMessage = spreadError,
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        )
                    }
                    item(key = "slide") {
                        InputPreference(
                            value = settings.slideText,
                            onValueChange = {
                                settings.slideText = it.filter { ch -> ch.isLetterOrDigit() || ch == 'x' || ch == 'X' }.take(18)
                            },
                            title = stringResource(Res.string.slide_title),
                            hint = stringResource(Res.string.slide_hint),
                            enabled = !running,
                            errorMessage = slideError,
                        )
                    }
                }
            }
        }

        item(key = "run") {
            PreferenceCategory(title = stringResource(Res.string.section_run))
            Card(modifier = Modifier.padding(horizontal = 16.dp).padding(bottom = 16.dp)) {
                CardListGroup {
                    item(key = "run_control") {
                        ButtonPreference(
                            title = stringResource(Res.string.run_title),
                            summary = runSummary,
                            buttonText = if (running) {
                                stringResource(Res.string.run_button_stop)
                            } else {
                                stringResource(Res.string.run_button_start)
                            },
                            enabled = running || blocking == null,
                            onButtonClick = onRunClick,
                        )
                    }
                    item(key = "log_row") {
                        ArrowPreference(
                            title = stringResource(Res.string.log_title),
                            summary = if (logs.isEmpty()) {
                                stringResource(Res.string.log_summary_empty)
                            } else {
                                stringResource(Res.string.log_summary_lines, logs.size)
                            },
                            onClick = onOpenLog,
                        )
                    }
                }
            }
        }

        item(key = "footer") {
            PagerFooterPreference(summary = stringResource(Res.string.footer_text))
        }
    }
}
