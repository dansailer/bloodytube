package app.bloodytube.ui.shell

import android.view.HapticFeedbackConstants
import androidx.compose.animation.core.*
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import app.bloodytube.data.Side
import app.bloodytube.ui.Ink
import app.bloodytube.ui.Nav
import kotlinx.coroutines.launch

private const val WIDE = 76f
private const val TALL = 36f
private const val GAP = 3f
private const val THUMB = (WIDE - GAP * 2) / 2

/** The two logos in a small capsule. A tap or a slide of the thumb goes to the other side. */
@Composable
fun SideSwitch(modifier: Modifier = Modifier) {
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current.density
    val place = if (Nav.side == Side.Music) 1f else 0f
    // 0 is YouTube, 1 is Music.
    val thumb = remember { Animatable(place) }
    LaunchedEffect(place) { thumb.animateTo(place, spring(0.6f, 420f)) }
    fun cross() { view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK); Nav.cross() }
    val slide = rememberDraggableState { by -> scope.launch { thumb.snapTo((thumb.value + by / (THUMB * density)).coerceIn(0f, 1f)) } }
    Spacer(
        modifier.size(WIDE.dp, 48.dp)
            .semantics { contentDescription = if (Nav.side == Side.Tube) "Switch to Music" else "Switch to YouTube" }
            .draggable(slide, Orientation.Horizontal, onDragStopped = { speed ->
                val far = kotlin.math.abs(thumb.value - place) + (if (place == 0f) speed else -speed) / (THUMB * density) * 0.12f
                if (far > 0.5f) cross() else thumb.animateTo(place, spring(0.6f, 420f), speed / (THUMB * density))
            })
            .clickable(null, null, role = Role.Button) { cross() }
            .drawWithCache {
                val art = SwitchArt(density)
                onDrawBehind { drawSwitch(art, thumb.value) }
            },
    )
}

private class SwitchArt(val dp: Float) {
    val tube = MarkShape(Side.Tube, 18f * dp)
    val music = MarkShape(Side.Music, 18f * dp)
    val line = Stroke(dp)
}

private fun DrawScope.drawSwitch(art: SwitchArt, at: Float) {
    val dp = art.dp
    val top = (size.height - TALL * dp) / 2
    val round = CornerRadius(TALL * dp / 2)
    drawRoundRect(Ink.Raised, Offset(0f, top), Size(size.width, TALL * dp), round)
    drawRoundRect(Ink.Line, Offset(dp / 2, top + dp / 2), Size(size.width - dp, TALL * dp - dp), round, art.line)
    drawThumb(art, (GAP + at * THUMB) * dp, top + GAP * dp)
    logo(art.tube, (GAP + THUMB / 2) * dp, 1f - at)
    logo(art.music, (GAP + THUMB * 1.5f) * dp, at)
}

private fun DrawScope.drawThumb(art: SwitchArt, x: Float, y: Float) {
    val dp = art.dp
    val tall = (TALL - GAP * 2) * dp
    drawRoundRect(Ink.Blood, Offset(x, y), Size(THUMB * dp, tall), CornerRadius(tall / 2))
}

/** [lit] 1 is white on the thumb, 0 is quiet on the capsule. */
private fun DrawScope.logo(mark: MarkShape, middle: Float, lit: Float) {
    val on = lit.coerceIn(0f, 1f)
    drawMark(mark, middle - mark.wide / 2, (size.height - mark.tall) / 2, face = lerp(Ink.Faint, Color.White, on), sign = lerp(Ink.Raised, Ink.Blood, on))
}
