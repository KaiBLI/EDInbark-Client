package io.github.kaibli.edinbark.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.media3.common.C
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import io.github.kaibli.edinbark.data.ApiClient
import io.github.kaibli.edinbark.data.Station
import io.github.kaibli.edinbark.playback.toMediaItem

/** The playback service's state for Compose, via a MediaController */
class PlayerState {
    private var controller: MediaController? = null

    var currentId by mutableStateOf<String?>(null)
        private set
    var metadata by mutableStateOf(MediaMetadata.EMPTY)
        private set
    /** the user wants audio */
    var playWhenReady by mutableStateOf(false)
        private set
    var isPlaying by mutableStateOf(false)
        private set
    var isBuffering by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)
        private set

    private val listener = object : Player.Listener {
        override fun onEvents(player: Player, events: Player.Events) = sync(player)
    }

    fun attach(controller: MediaController) {
        this.controller = controller
        controller.addListener(listener)
        sync(controller)
    }

    fun detach() {
        controller?.removeListener(listener)
        controller = null
    }

    private fun sync(player: Player) {
        currentId = player.currentMediaItem?.mediaId
        metadata = player.mediaMetadata
        playWhenReady = player.playWhenReady
        isPlaying = player.isPlaying
        isBuffering = player.playbackState == Player.STATE_BUFFERING
        error = player.playerError?.let { "Connection lost, reconnecting…" }
    }

    fun play(stations: List<Station>, index: Int, api: ApiClient) {
        val c = controller ?: return
        c.setMediaItems(stations.map { it.toMediaItem(api) }, index, C.TIME_UNSET)
        c.prepare()
        c.play()
    }

    fun toggle() {
        val c = controller ?: return
        if (c.playWhenReady) {
            c.pause()
        } else {
            if (c.playbackState == Player.STATE_IDLE) c.prepare()
            c.play()
        }
    }

    fun next() {
        controller?.seekToNextMediaItem()
    }

    fun previous() {
        controller?.seekToPreviousMediaItem()
    }

    /** Server changed: the queue belongs to the old server */
    fun clear() {
        controller?.run {
            stop()
            clearMediaItems()
        }
    }
}
