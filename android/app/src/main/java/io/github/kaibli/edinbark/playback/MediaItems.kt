package io.github.kaibli.edinbark.playback

import android.net.Uri
import android.os.Bundle
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import io.github.kaibli.edinbark.data.ApiClient
import io.github.kaibli.edinbark.data.Station

// What the service needs to know about a station travels in the MediaItem's
// RequestMetadata: a MediaItem's URI does not survive the controller -> session
// hop, RequestMetadata does (see PlaybackService.onAddMediaItems).

internal const val EXTRA_EVENTS_URL = "events_url"
internal const val EXTRA_SLIDE_URL = "slide_url"
internal const val EXTRA_STATION_LABEL = "station_label"
internal const val EXTRA_ENSEMBLE_LABEL = "ensemble_label"

fun Station.toMediaItem(api: ApiClient): MediaItem {
    val extras = Bundle().apply {
        putString(EXTRA_EVENTS_URL, api.eventsUrl(this@toMediaItem))
        putString(EXTRA_SLIDE_URL, api.slideBaseUrl(this@toMediaItem))
        putString(EXTRA_STATION_LABEL, label)
        putString(EXTRA_ENSEMBLE_LABEL, ensembleLabel)
    }
    val streamUri = Uri.parse(api.streamUrl(this))

    return MediaItem.Builder()
        .setMediaId(id)
        .setUri(streamUri)
        .setRequestMetadata(
            MediaItem.RequestMetadata.Builder()
                .setMediaUri(streamUri)
                .setExtras(extras)
                .build(),
        )
        .setMediaMetadata(
            MediaMetadata.Builder()
                .setTitle(label)
                .setArtist(ensembleLabel)
                .setStation(label)
                .setAlbumTitle(ensembleLabel)
                .setIsPlayable(true)
                .setIsBrowsable(false)
                .build(),
        )
        .build()
}
