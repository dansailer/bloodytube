package app.bloodytube.ui.shell

import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.dp
import app.bloodytube.ui.Ink
import kotlin.math.min

@Composable
internal fun BarSelection(middle: () -> Float, wide: Float, modifier: Modifier) {
    Spacer(modifier.drawBehind {
        val top = BAR_EDGE.toPx()
        val w = min(wide * size.width - 4f * density, 84f * density)
        val h = size.height - top * 2
        drawRoundRect(Ink.Blood, Offset(middle() * size.width - w / 2, top), Size(w, h), CornerRadius(h * 0.24f))
    })
}
