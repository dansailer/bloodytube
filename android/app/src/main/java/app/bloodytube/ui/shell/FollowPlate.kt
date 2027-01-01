package app.bloodytube.ui.shell

import androidx.compose.animation.*
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import app.bloodytube.ui.Ink
import app.bloodytube.ui.Type

private const val FILL = 820

@Composable
fun FollowPlate(on: Boolean, channel: String, tall: Dp, modifier: Modifier = Modifier) = key(channel) {
    val level = remember { Animatable(if (on) 1f else 0f) }
    LaunchedEffect(on) { level.animateTo(if (on) 1f else 0f, tween(FILL, easing = FastOutSlowInEasing)) }
    val art = Modifier.background(lerp(Ink.Blood, Ink.Dried, level.value), RoundedCornerShape(percent = 24))
    Box(modifier.heightIn(min = tall).then(art).padding(horizontal = 14.dp), Alignment.Center) {
        AnimatedContent(on, transitionSpec = {
            val way = if (targetState) 1 else -1
            (slideInVertically(tween(320, 170)) { it * way } + fadeIn(tween(260, 190)) togetherWith slideOutVertically(tween(300)) { -it * way } + fadeOut(tween(220))) using SizeTransform(false) { _, _ -> tween(420, 120) }
        }, label = "follow") { yes ->
            Row(Modifier.padding(vertical = 6.dp), Arrangement.spacedBy(5.dp), Alignment.CenterVertically) {
                if (yes) Icon(Icons.Rounded.Check, null, Modifier.size(17.dp), Color.White)
                Text(if (yes) "Subscribed" else "Subscribe", style = Type.Label, color = Color.White, maxLines = 1, softWrap = false)
            }
        }
    }
}
