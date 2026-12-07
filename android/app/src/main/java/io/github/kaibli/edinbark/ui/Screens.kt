package io.github.kaibli.edinbark.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.SkipNext
import androidx.compose.material.icons.filled.SkipPrevious
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledIconButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ListItem
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import coil.compose.AsyncImage
import io.github.kaibli.edinbark.data.ApiClient
import io.github.kaibli.edinbark.data.DirectoryEnsemble
import io.github.kaibli.edinbark.data.displayLabel
import io.github.kaibli.edinbark.data.stations

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EdinbarkApp(player: PlayerState, vm: AppViewModel = viewModel()) {
    var showSettings by remember { mutableStateOf(vm.api == null) }
    var expanded by remember { mutableStateOf(false) }
    val selected = vm.selected
    val api = vm.api

    BackHandler(enabled = expanded || selected != null) {
        if (expanded) expanded = false else vm.selected = null
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Text(
                        selected?.displayLabel ?: "Ensembles",
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                },
                navigationIcon = {
                    if (selected != null) {
                        IconButton(onClick = { vm.selected = null }) {
                            Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                        }
                    }
                },
                actions = {
                    IconButton(onClick = vm::load, enabled = !vm.loading && api != null) {
                        Icon(Icons.Filled.Refresh, contentDescription = "Reload")
                    }
                    IconButton(onClick = { showSettings = true }) {
                        Icon(Icons.Filled.Settings, contentDescription = "Server settings")
                    }
                },
            )
        },
        bottomBar = {
            if (player.currentId != null) {
                MiniPlayer(player, expanded) { expanded = !expanded }
            }
        },
    ) { padding ->
        Box(Modifier.padding(padding).fillMaxSize()) {
            val error = vm.error
            when {
                api == null -> Message("Set the address of your EDInbark server.") { showSettings = true }
                error != null && vm.ensembles.isEmpty() -> Message(error) { showSettings = true }
                selected != null -> ServiceList(selected, player, api)
                vm.loading && vm.ensembles.isEmpty() ->
                    CircularProgressIndicator(Modifier.align(Alignment.Center))
                else -> EnsembleList(vm.ensembles) { vm.selected = it }
            }
        }
    }

    if (showSettings) {
        SettingsDialog(
            current = vm.serverUrl,
            onDismiss = { showSettings = false },
            onSave = {
                if (it != vm.serverUrl) player.clear()
                vm.updateServerUrl(it)
                showSettings = false
            },
        )
    }
}

@Composable
private fun Message(text: String, onSettings: () -> Unit) {
    Column(
        Modifier.fillMaxSize().padding(24.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(text, textAlign = TextAlign.Center)
        TextButton(onClick = onSettings) { Text("Server settings") }
    }
}

@Composable
private fun EnsembleList(ensembles: List<DirectoryEnsemble>, onSelect: (DirectoryEnsemble) -> Unit) {
    LazyColumn(Modifier.fillMaxSize()) {
        items(ensembles, key = { "${it.host}:${it.port}" }) { e ->
            ListItem(
                headlineContent = { Text(e.displayLabel) },
                supportingContent = { Text("${e.stations().size} services · ${e.host}:${e.port}") },
                modifier = Modifier.clickable { onSelect(e) },
            )
            HorizontalDivider()
        }
    }
}

@Composable
private fun ServiceList(ensemble: DirectoryEnsemble, player: PlayerState, api: ApiClient) {
    val stations = remember(ensemble) { ensemble.stations() }
    if (stations.isEmpty()) {
        Text("No audio services in this ensemble.", Modifier.padding(24.dp))
        return
    }
    LazyColumn(Modifier.fillMaxSize()) {
        itemsIndexed(stations, key = { _, s -> s.id }) { index, s ->
            val current = s.id == player.currentId
            ListItem(
                headlineContent = {
                    Text(s.label, color = if (current) MaterialTheme.colorScheme.primary else LocalContentColor.current)
                },
                supportingContent = { Text(s.format) },
                trailingContent = {
                    if (current && player.isPlaying) {
                        Icon(Icons.Filled.GraphicEq, contentDescription = "Playing", tint = MaterialTheme.colorScheme.primary)
                    }
                },
                modifier = Modifier.clickable { player.play(stations, index, api) },
            )
            HorizontalDivider()
        }
    }
}

@Composable
private fun PlayButton(player: PlayerState, size: Dp) {
    FilledIconButton(onClick = player::toggle, modifier = Modifier.size(size)) {
        when {
            player.playWhenReady && player.isBuffering ->
                CircularProgressIndicator(
                    Modifier.size(size / 2),
                    strokeWidth = 2.dp,
                    color = LocalContentColor.current,
                )
            player.playWhenReady -> Icon(Icons.Filled.Stop, contentDescription = "Stop")
            else -> Icon(Icons.Filled.PlayArrow, contentDescription = "Play")
        }
    }
}

@Composable
private fun MiniPlayer(player: PlayerState, expanded: Boolean, onToggleExpanded: () -> Unit) {
    val meta = player.metadata
    val station = meta.station?.toString().orEmpty()
    val status = player.error
        ?: if (player.playWhenReady && player.isBuffering) "Connecting…" else meta.title?.toString().orEmpty()

    Surface(tonalElevation = 3.dp) {
        Column(Modifier.fillMaxWidth().navigationBarsPadding().padding(12.dp)) {
            if (expanded) {
                AsyncImage(
                    model = meta.artworkUri,
                    contentDescription = "Slideshow",
                    contentScale = ContentScale.Fit,
                    modifier = Modifier
                        .fillMaxWidth()
                        .aspectRatio(4f / 3f)
                        .clip(RoundedCornerShape(12.dp))
                        .background(MaterialTheme.colorScheme.surfaceVariant),
                )
                Spacer(Modifier.height(16.dp))
                Text(
                    meta.title?.toString().orEmpty(),
                    style = MaterialTheme.typography.titleLarge,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth(),
                )
                Text(
                    meta.artist?.toString().orEmpty(),
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(
                    Modifier.fillMaxWidth().padding(vertical = 16.dp),
                    horizontalArrangement = Arrangement.SpaceEvenly,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    IconButton(onClick = player::previous) {
                        Icon(Icons.Filled.SkipPrevious, contentDescription = "Previous service")
                    }
                    PlayButton(player, 64.dp)
                    IconButton(onClick = player::next) {
                        Icon(Icons.Filled.SkipNext, contentDescription = "Next service")
                    }
                }
            }

            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Row(
                    Modifier.weight(1f).clickable(onClick = onToggleExpanded),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    AsyncImage(
                        model = meta.artworkUri,
                        contentDescription = null,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .size(48.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .background(MaterialTheme.colorScheme.surfaceVariant),
                    )
                    Spacer(Modifier.width(12.dp))
                    Column {
                        Text(station, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(
                            status,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
                if (!expanded) PlayButton(player, 48.dp)
            }
        }
    }
}

@Composable
private fun SettingsDialog(current: String, onDismiss: () -> Unit, onSave: (String) -> Unit) {
    var draft by remember { mutableStateOf(current) }
    val valid = ApiClient.from(draft) != null

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("EDInbark server") },
        text = {
            Column {
                OutlinedTextField(
                    value = draft,
                    onValueChange = { draft = it },
                    label = { Text("Server URL") },
                    placeholder = { Text("http://10.3.70.181:3001") },
                    singleLine = true,
                    isError = draft.isNotBlank() && !valid,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Uri),
                )
                Spacer(Modifier.height(8.dp))
                Text(
                    "The address of the EDInbark web UI. For its HTTPS port, install the server's certificate on this device first.",
                    style = MaterialTheme.typography.bodySmall,
                )
            }
        },
        confirmButton = {
            TextButton(onClick = { onSave(draft.trim()) }, enabled = valid) { Text("Save") }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Cancel") }
        },
    )
}
