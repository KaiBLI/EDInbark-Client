package io.github.kaibli.edinbark.data

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// Types of the EDInbark server API - see api/openapi.yaml. Unknown fields are ignored.

@Serializable
data class AudioFormat(
    val codec: String = "",
    val bitrate: Int = 0,
)

@Serializable
data class ServiceComponent(
    @SerialName("subchannel_id") val subchannelId: Int? = null,
    /** "aac" / "mp2", null for non-audio components */
    @SerialName("audio_codec") val audioCodec: String? = null,
    @SerialName("audio_format") val audioFormat: AudioFormat? = null,
)

@Serializable
data class Service(
    val sid: Int,
    val label: String? = null,
    val components: List<ServiceComponent> = emptyList(),
)

@Serializable
data class DirectoryEnsemble(
    val host: String,
    val port: Int,
    val label: String? = null,
    val services: List<Service> = emptyList(),
)

@Serializable
data class DlPlusTag(
    val kind: String,
    val value: String,
)

@Serializable
data class DynamicLabel(
    val scid: Int,
    val label: String,
    @SerialName("dl_plus") val dlPlus: List<DlPlusTag>? = null,
)

@Serializable
data class Slide(
    val scid: Int,
    val mimetype: String,
    val md5: String,
)

/** A playable audio service */
data class Station(
    val host: String,
    val port: Int,
    val sid: Int,
    val label: String,
    val ensembleLabel: String,
    /** e.g. "HE-AAC-v2 · 72 kbit/s" */
    val format: String,
) {
    val id: String get() = "$host:$port/$sid"
}

val DirectoryEnsemble.displayLabel: String
    get() = label?.trim()?.takeIf { it.isNotEmpty() } ?: "Ensemble $host:$port"

/** Audio services, sorted by label */
fun DirectoryEnsemble.stations(): List<Station> =
    services.mapNotNull { service ->
        val audio = service.components.firstOrNull { it.audioCodec != null } ?: return@mapNotNull null
        Station(
            host = host,
            port = port,
            sid = service.sid,
            label = service.label?.trim()?.takeIf { it.isNotEmpty() }
                ?: "Service 0x%04X".format(service.sid),
            ensembleLabel = displayLabel,
            format = audio.audioFormat?.let { "${it.codec} · ${it.bitrate} kbit/s" } ?: "",
        )
    }.sortedBy { it.label.lowercase() }

/** DL+ title / artist if signalled, the plain DL text otherwise */
fun nowPlaying(dl: DynamicLabel?, stationLabel: String, ensembleLabel: String): Pair<String, String> {
    val tags = dl?.dlPlus.orEmpty()
    fun tag(kind: String) = tags.firstOrNull { it.kind == kind }?.value
    tag("ITEM_TITLE")?.let { return it to (tag("ITEM_ARTIST") ?: stationLabel) }
    if (!dl?.label.isNullOrEmpty()) return dl!!.label to stationLabel
    return stationLabel to ensembleLabel
}
