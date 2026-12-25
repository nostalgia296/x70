package com.x70.root.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import com.x70.root.runner.ExploitRunner
import io.github.suqi8.coui.kmp.nav.core.NavDisplay
import io.github.suqi8.coui.kmp.nav.core.NavKey
import io.github.suqi8.coui.kmp.nav.core.rememberNavBackStack
import io.github.suqi8.coui.kmp.theme.COUITheme
import io.github.suqi8.coui.kmp.theme.ColorSchemeMode
import io.github.suqi8.coui.kmp.theme.ThemeController
import kotlinx.serialization.Serializable

@Serializable
sealed interface Route : NavKey {
    @Serializable
    data object Main : Route

    @Serializable
    data object Log : Route
}

@Composable
fun App(
    runner: ExploitRunner,
    modifier: Modifier = Modifier,
) {
    val controller = remember { ThemeController(ColorSchemeMode.MonetSystem) }
    val settings = remember(runner) { MainSettings(runner.deviceInfo) }
    COUITheme(controller = controller) {
        val backStack = rememberNavBackStack<Route>(Route.Main)
        NavDisplay(
            backStack = backStack,
            modifier = modifier,
            onBack = { backStack.removeLastOrNull() },
        ) {
            entry<Route.Main> {
                MainPage(
                    runner = runner,
                    settings = settings,
                    onOpenLog = { if (backStack.lastOrNull() == Route.Main) backStack.add(Route.Log) },
                )
            }
            entry<Route.Log> {
                LogPage(
                    runner = runner,
                    onBack = { backStack.removeLastOrNull() },
                )
            }
        }
    }
}
