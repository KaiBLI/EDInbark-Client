package io.github.kaibli.edinbark.data

import android.content.Context

object Settings {
    private const val PREFS = "settings"
    private const val SERVER_URL = "server_url"

    /** The EDInbark server, e.g. "http://10.3.70.181:3001" */
    fun serverUrl(context: Context): String =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(SERVER_URL, null).orEmpty()

    fun setServerUrl(context: Context, url: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(SERVER_URL, url).apply()
    }
}
