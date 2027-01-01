package app.bloodytube.ui.shell

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.unit.Dp
import app.bloodytube.data.Side
import app.bloodytube.ui.Ink

@Composable
fun SideMark(side: Side, tall: Dp, modifier: Modifier = Modifier) {
    Spacer(modifier.size(tall).drawWithCache {
        val mark = MarkShape(side, size.height)
        onDrawBehind { drawMark(mark, 0f, 0f) }
    })
}

internal class MarkShape(side: Side, val tall: Float) {
    private val tube = side == Side.Tube
    val wide = tall
    val face = Path().apply { addRoundRect(RoundRect(0f, 0f, wide, tall, CornerRadius(tall * 0.24f))) }
    val sign = Path().apply { fillType = PathFillType.EvenOdd; if (!tube) ring(this); play(this, tall * if (tube) 0.21f else 0.14f) }

    private fun ring(p: Path) {
        val mid = Offset(wide / 2, tall / 2)
        p.addOval(Rect(mid, tall * 0.36f))
        p.addOval(Rect(mid, tall * 0.305f))
    }

    /** A play triangle with soft corners, [r] from its middle to its top. */
    private fun play(p: Path, r: Float) {
        val (l, t, b) = Triple(wide / 2 - r * 0.72f, tall / 2 - r * 1.12f, tall / 2 + r * 1.12f)
        val nose = wide / 2 + r * 1.18f
        val soft = 0.14f
        fun mix(a: Float, z: Float) = a + (z - a) * soft
        val mid = tall / 2
        p.moveTo(l, mix(t, b))
        p.quadraticTo(l, t, mix(l, nose), mix(t, mid))
        p.lineTo(mix(nose, l), mix(mid, t))
        p.quadraticTo(nose, mid, mix(nose, l), mix(mid, b))
        p.lineTo(mix(l, nose), mix(b, mid))
        p.quadraticTo(l, b, l, mix(b, t))
        p.close()
    }

}

internal fun DrawScope.drawMark(m: MarkShape, left: Float, top: Float, alpha: Float = 1f, face: Color = Ink.Blood, sign: Color = Color.White) = translate(left, top) {
    drawPath(m.face, face, alpha)
    drawPath(m.sign, sign, alpha)
}
