package io.github.kaibli.edinbark.playback

import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import io.github.kaibli.edinbark.data.ApiClient
import io.github.kaibli.edinbark.data.DynamicLabel
import io.github.kaibli.edinbark.data.Slide
import io.github.kaibli.edinbark.data.nowPlaying
import kotlinx.serialization.decodeFromString
import okhttp3.Request
import okhttp3.Response
import okhttp3.sse.EventSource
import okhttp3.sse.EventSourceListener
import okhttp3.sse.EventSources

/**
 * Plays the server's AAC streams in the background, with the media notification and
 * lock-screen controls (Media3). Follows the current service's live events and puts
 * DL text and slideshow images into the session metadata, so the notification and
 * the app's UI both show them.
 */
class PlaybackService : MediaSessionService() {

    private var session: MediaSession? = null
    private lateinit var player: ExoPlayer
    private val main = Handler(Looper.getMainLooper())

    private var events: EventSource? = null
    private var eventsFor: String? = null

    private var retryDelayMs = RETRY_MIN_MS
    private var pausedAt = 0L

    override fun onCreate() {
        super.onCreate()
        player = ExoPlayer.Builder(this)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(C.USAGE_MEDIA)
                    .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
                    .build(),
                /* handleAudioFocus = */ true,
            )
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .build()
        player.addListener(listener)
        session = MediaSession.Builder(this, player).setCallback(callback).build()
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? = session

    override fun onTaskRemoved(rootIntent: Intent?) {
        if (!player.playWhenReady || player.mediaItemCount == 0) stopSelf()
    }

    override fun onDestroy() {
        closeEvents()
        main.removeCallbacksAndMessages(null)
        session?.run {
            player.release()
            release()
        }
        session = null
        super.onDestroy()
    }

    private val callback = object : MediaSession.Callback {
        // the URI is stripped on the way from the controller: restore it
        override fun onAddMediaItems(
            mediaSession: MediaSession,
            controller: MediaSession.ControllerInfo,
            mediaItems: MutableList<MediaItem>,
        ): ListenableFuture<MutableList<MediaItem>> =
            Futures.immediateFuture(
                mediaItems.map { it.buildUpon().setUri(it.requestMetadata.mediaUri).build() }.toMutableList(),
            )
    }

    private val listener = object : Player.Listener {
        override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
            openEvents(mediaItem)
        }

        override fun onIsPlayingChanged(isPlaying: Boolean) {
            if (isPlaying) retryDelayMs = RETRY_MIN_MS
        }

        override fun onPlayWhenReadyChanged(playWhenReady: Boolean, reason: Int) {
            if (!playWhenReady) {
                pausedAt = SystemClock.elapsedRealtime()
            } else if (pausedAt > 0 && SystemClock.elapsedRealtime() - pausedAt > RESUME_LIVE_AFTER_MS) {
                // a live stream: after a pause, reconnect instead of playing the old buffer
                player.seekToDefaultPosition()
            }
        }

        override fun onPlayerError(error: PlaybackException) {
            if (player.playWhenReady) scheduleRetry()
        }

        override fun onPlaybackStateChanged(playbackState: Int) {
            // a live stream only "ends" when the connection drops
            if (playbackState == Player.STATE_ENDED && player.playWhenReady) scheduleRetry()
        }
    }

    // --- reconnecting ---------------------------------------------------------

    private val retry = Runnable {
        if (player.mediaItemCount > 0 && player.playWhenReady) {
            player.seekToDefaultPosition()
            player.prepare()
        }
    }

    private fun scheduleRetry() {
        main.removeCallbacks(retry)
        main.postDelayed(retry, retryDelayMs)
        retryDelayMs = (retryDelayMs * 2).coerceAtMost(RETRY_MAX_MS)
    }

    // --- live events (DL, slideshow) ------------------------------------------

    private fun openEvents(item: MediaItem?) {
        val id = item?.mediaId
        if (id == eventsFor && events != null) return
        closeEvents()
        eventsFor = id
        val url = item?.requestMetadata?.extras?.getString(EXTRA_EVENTS_URL) ?: return

        val request = Request.Builder().url(url).header("Accept", "text/event-stream").build()
        events = EventSources.createFactory(ApiClient.http).newEventSource(
            request,
            object : EventSourceListener() {
                override fun onEvent(eventSource: EventSource, id: String?, type: String?, data: String) {
                    main.post { if (events === eventSource) handleEvent(type, data) }
                }

                override fun onClosed(eventSource: EventSource) = reconnect(eventSource)

                override fun onFailure(eventSource: EventSource, t: Throwable?, response: Response?) =
                    reconnect(eventSource)
            },
        )
    }

    private fun reconnect(eventSource: EventSource) {
        main.postDelayed({
            if (events === eventSource) {
                events = null
                openEvents(player.currentMediaItem)
            }
        }, EVENTS_RECONNECT_MS)
    }

    private fun closeEvents() {
        val es = events
        events = null
        eventsFor = null
        es?.cancel()
    }

    private fun handleEvent(type: String?, data: String) {
        val item = player.currentMediaItem ?: return
        val extras = item.requestMetadata.extras ?: return
        val metadata = item.mediaMetadata.buildUpon()

        when (type) {
            "dl" -> {
                val dl = runCatching { ApiClient.json.decodeFromString<DynamicLabel>(data) }.getOrNull() ?: return
                val (title, artist) = nowPlaying(
                    dl,
                    extras.getString(EXTRA_STATION_LABEL).orEmpty(),
                    extras.getString(EXTRA_ENSEMBLE_LABEL).orEmpty(),
                )
                metadata.setTitle(title).setArtist(artist)
            }
            "sls" -> {
                val slide = runCatching { ApiClient.json.decodeFromString<Slide>(data) }.getOrNull() ?: return
                val base = extras.getString(EXTRA_SLIDE_URL) ?: return
                metadata.setArtworkUri(Uri.parse(ApiClient.slideUrl(base, slide.md5)))
            }
            else -> return // status, ensemble, stats: not shown on the lock screen
        }

        // same stream URI: Media3 updates the item without interrupting playback
        player.replaceMediaItem(
            player.currentMediaItemIndex,
            item.buildUpon().setMediaMetadata(metadata.build()).build(),
        )
    }

    private companion object {
        const val RETRY_MIN_MS = 1_000L
        const val RETRY_MAX_MS = 30_000L
        const val RESUME_LIVE_AFTER_MS = 5_000L
        const val EVENTS_RECONNECT_MS = 5_000L
    }
}
