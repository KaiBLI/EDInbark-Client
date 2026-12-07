package io.github.kaibli.edinbark.ui

import android.app.Application
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import io.github.kaibli.edinbark.data.ApiClient
import io.github.kaibli.edinbark.data.DirectoryEnsemble
import io.github.kaibli.edinbark.data.Settings
import io.github.kaibli.edinbark.data.displayLabel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

class AppViewModel(app: Application) : AndroidViewModel(app) {

    var serverUrl by mutableStateOf(Settings.serverUrl(app))
        private set
    val api: ApiClient? get() = ApiClient.from(serverUrl)

    var ensembles by mutableStateOf<List<DirectoryEnsemble>>(emptyList())
        private set
    var loading by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)
        private set
    /** the ensemble whose services are shown, null: the ensemble list */
    var selected by mutableStateOf<DirectoryEnsemble?>(null)

    private var loadJob: Job? = null

    init {
        load()
    }

    fun updateServerUrl(url: String) {
        serverUrl = url.trim()
        Settings.setServerUrl(getApplication(), serverUrl)
        selected = null
        ensembles = emptyList()
        load()
    }

    fun load() {
        loadJob?.cancel()
        val api = api ?: run {
            error = null
            ensembles = emptyList()
            return
        }
        loadJob = viewModelScope.launch {
            loading = true
            try {
                val list = api.ensembles().sortedBy { it.displayLabel.lowercase() }
                ensembles = list
                error = null
                // keep the open ensemble, with fresh data
                selected = selected?.let { s -> list.firstOrNull { it.host == s.host && it.port == s.port } }
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                error = e.message ?: "Server not reachable"
            } finally {
                loading = false
            }
        }
    }
}
