<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import { ApiError } from './api/client'
import type { DirectoryEnsemble } from './api/types'
import EnsembleList from './components/EnsembleList.vue'
import NowPlaying from './components/NowPlaying.vue'
import ServerSettings from './components/ServerSettings.vue'
import ServiceList from './components/ServiceList.vue'
import { api, shownLogo } from './state/settings'
import { ensembleLabel } from './state/stations'

const ensembles = ref<DirectoryEnsemble[]>([])
const loading = ref(false)
const error = ref<string | null>(null)
const selected = ref<DirectoryEnsemble | null>(null)
const showSettings = ref(false)

let abort: AbortController | null = null

async function load() {
  abort?.abort()
  const ctrl = new AbortController()
  abort = ctrl
  loading.value = true
  error.value = null
  try {
    const list = await api.value.ensembles(ctrl.signal)
    ensembles.value = list.sort((a, b) => ensembleLabel(a).localeCompare(ensembleLabel(b)))
    // keep the open ensemble, with fresh data
    if (selected.value) {
      const { host, port } = selected.value
      selected.value = list.find((e) => e.host === host && e.port === port) ?? null
    }
  } catch (e) {
    if (ctrl.signal.aborted) return
    error.value = e instanceof ApiError ? e.message : String(e)
  } finally {
    if (abort === ctrl) loading.value = false
  }
}

watch(api, load, { immediate: true })
onBeforeUnmount(() => abort?.abort())

const title = computed(() => (selected.value ? ensembleLabel(selected.value) : 'Ensembles'))
</script>

<template>
  <div class="app">
    <header class="topbar">
      <div v-if="shownLogo" class="brand">
        <img :src="shownLogo" alt="Logo" />
      </div>
      <div class="topbar-row">
        <button v-if="selected" class="icon-btn" aria-label="Back" @click="selected = null">‹</button>
        <h1>{{ title }}</h1>
        <button class="icon-btn" aria-label="Reload" :disabled="loading" @click="load">⟳</button>
        <button class="icon-btn" aria-label="Settings" @click="showSettings = true">⚙</button>
      </div>
    </header>

    <main class="content">
      <p v-if="error" class="notice error">
        {{ error }}
        <button class="link" @click="showSettings = true">Settings</button>
      </p>
      <p v-else-if="loading && !ensembles.length" class="notice">Loading…</p>

      <ServiceList v-if="selected" :ensemble="selected" />
      <EnsembleList v-else :ensembles="ensembles" @select="selected = $event" />
    </main>

    <NowPlaying />

    <ServerSettings v-if="showSettings" @close="showSettings = false" />
  </div>
</template>
