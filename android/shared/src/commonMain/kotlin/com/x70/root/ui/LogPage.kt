package com.x70.root.ui

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.x70.root.resources.Res
import com.x70.root.resources.action_clear
import com.x70.root.resources.log_empty_summary
import com.x70.root.resources.log_empty_title
import com.x70.root.resources.log_title
import com.x70.root.runner.ExploitRunner
import io.github.suqi8.coui.kmp.basic.Card
import io.github.suqi8.coui.kmp.basic.EmptyState
import io.github.suqi8.coui.kmp.basic.Icon
import io.github.suqi8.coui.kmp.basic.IconButton
import io.github.suqi8.coui.kmp.basic.Text
import io.github.suqi8.coui.kmp.icon.COUIIcons
import io.github.suqi8.coui.kmp.icon.extended.Delete
import io.github.suqi8.coui.kmp.theme.COUITheme
import io.github.suqi8.coui.kmp.theme.Colors
import org.jetbrains.compose.resources.stringResource

private fun buildLogText(logs: List<String>, colors: Colors) = buildAnnotatedString {
    logs.forEachIndexed { index, line ->
        if (index > 0) append('\n')
        val lineColor = when {
            line.startsWith("[+]") -> colors.success
            line.startsWith("[-]") -> colors.error
            line.startsWith("[*]") || line.startsWith("[child]") || line.startsWith("[ksu]") -> colors.primaryText
            else -> colors.labelPrimary
        }
        withStyle(SpanStyle(color = lineColor)) { append(line) }
    }
}

@Composable
internal fun LogPage(
    runner: ExploitRunner,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val logs by runner.logs.collectAsState()
    val colors = COUITheme.colorScheme
    CouiPage(
        title = stringResource(Res.string.log_title),
        modifier = modifier,
        onBack = onBack,
        wide = isWideWindow(),
        actions = {
            if (logs.isNotEmpty()) {
                IconButton(onClick = { runner.clearLogs() }) {
                    Icon(
                        imageVector = COUIIcons.Delete,
                        contentDescription = stringResource(Res.string.action_clear),
                        tint = colors.labelPrimary,
                    )
                }
            }
        },
    ) {
        if (logs.isEmpty()) {
            item(key = "empty") {
                EmptyState(
                    title = stringResource(Res.string.log_empty_title),
                    subtitle = stringResource(Res.string.log_empty_summary),
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 32.dp),
                )
            }
        } else {
            item(key = "logs") {
                Card(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .padding(bottom = 16.dp),
                    // Card 会按圆角裁剪内容，留出内边距避免日志文字被切角。
                    insideMargin = PaddingValues(16.dp),
                ) {
                    SelectionContainer {
                        Text(
                            text = buildLogText(logs, colors),
                            style = COUITheme.textStyles.bodyS.copy(
                                fontFamily = FontFamily.Monospace,
                                lineHeight = 18.sp,
                            ),
                        )
                    }
                }
            }
        }
    }
}
