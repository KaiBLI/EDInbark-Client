package io.github.kaibli.edinbark.data

import java.io.IOException
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.json.Json
import okhttp3.HttpUrl
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.OkHttpClient
import okhttp3.Request

/** Client for an EDInbark server (the web UI's address, see api/openapi.yaml) */
class ApiClient private constructor(val base: HttpUrl) {

    suspend fun ensembles(): List<DirectoryEnsemble> = withContext(Dispatchers.IO) {
        val request = Request.Builder().url(base.newBuilder().addPathSegment("ensembles").build()).build()
        http.newCall(request).execute().use { response ->
            if (!response.isSuccessful) throw IOException("Ensemble directory: HTTP ${response.code}")
            json.decodeFromString<List<DirectoryEnsemble>>(response.body?.string().orEmpty())
        }
    }

    fun streamUrl(station: Station): String =
        service(station).addPathSegment("stream.aac").build().toString()

    fun eventsUrl(station: Station): String =
        service(station).addPathSegment("events").build().toString()

    /** without the cache-busting `v` parameter, see [slideUrl] */
    fun slideBaseUrl(station: Station): String =
        service(station).addPathSegment("sls").build().toString()

    private fun service(station: Station): HttpUrl.Builder =
        base.newBuilder()
            .addPathSegments("api/v1/sources")
            .addPathSegment(station.host)
            .addPathSegment(station.port.toString())
            .addPathSegment("services")
            .addPathSegment(station.sid.toString())

    companion object {
        /** shared by all requests. The events stream sends a keep-alive every 15 s */
        val http: OkHttpClient = OkHttpClient.Builder()
            .readTimeout(60, TimeUnit.SECONDS)
            .build()

        val json = Json { ignoreUnknownKeys = true }

        /** null unless [url] is an http(s) URL */
        fun from(url: String): ApiClient? = url.trim().toHttpUrlOrNull()?.let(::ApiClient)

        /** `md5` makes the URL change with the image, so caches never return an old one */
        fun slideUrl(slideBaseUrl: String, md5: String): String =
            slideBaseUrl.toHttpUrlOrNull()?.newBuilder()?.addQueryParameter("v", md5)?.build()?.toString()
                ?: slideBaseUrl
    }
}
