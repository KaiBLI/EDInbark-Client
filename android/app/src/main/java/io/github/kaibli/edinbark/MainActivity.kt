package io.github.kaibli.edinbark

import android.content.ComponentName
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.core.content.ContextCompat
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture
import io.github.kaibli.edinbark.playback.PlaybackService
import io.github.kaibli.edinbark.ui.EdinbarkApp
import io.github.kaibli.edinbark.ui.EdinbarkTheme
import io.github.kaibli.edinbark.ui.PlayerState

class MainActivity : ComponentActivity() {

    private val playerState = PlayerState()
    private var controllerFuture: ListenableFuture<MediaController>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            EdinbarkTheme {
                EdinbarkApp(playerState)
            }
        }
    }

    override fun onStart() {
        super.onStart()
        val token = SessionToken(this, ComponentName(this, PlaybackService::class.java))
        val future = MediaController.Builder(this, token).buildAsync()
        controllerFuture = future
        future.addListener({ playerState.attach(future.get()) }, ContextCompat.getMainExecutor(this))
    }

    override fun onStop() {
        playerState.detach()
        controllerFuture?.let { MediaController.releaseFuture(it) }
        controllerFuture = null
        super.onStop()
    }
}
