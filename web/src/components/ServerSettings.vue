<script setup lang="ts">
import { ref } from 'vue'
import { logo, logoFromFile, saveLogo, serverLogo, serverUrl } from '../state/settings'

const emit = defineEmits<{ close: [] }>()

const draft = ref(serverUrl.value)
const draftLogo = ref(logo.value)
const logoError = ref<string | null>(null)
const logoBusy = ref(false)
const fileInput = ref<HTMLInputElement | null>(null)

async function pickLogo(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  input.value = '' // picking the same file again still fires change
  if (!file) return
  logoError.value = null
  logoBusy.value = true
  try {
    draftLogo.value = await logoFromFile(file)
  } catch (e) {
    logoError.value = e instanceof Error ? e.message : String(e)
  } finally {
    logoBusy.value = false
  }
}

function save() {
  if (draftLogo.value !== logo.value && !saveLogo(draftLogo.value)) {
    logoError.value = 'Not enough browser storage for this logo: try a smaller image'
    return
  }
  serverUrl.value = draft.value.trim()
  emit('close')
}
</script>

<template>
  <div class="sheet-backdrop" @click.self="emit('close')">
    <form class="sheet" @submit.prevent="save">
      <h2>Settings</h2>
      <label>
        EDInbark server URL
        <input
          v-model="draft"
          type="url"
          inputmode="url"
          autocapitalize="off"
          autocomplete="url"
          placeholder="https://10.3.70.181:3443"
        />
      </label>
      <p class="hint">
        The address of the EDInbark web UI. Leave empty to use the server this page
        is served from. A page opened over HTTPS can only use an HTTPS server.
      </p>

      <div class="field">
        <span class="field-label">Logo</span>
        <div class="logo-preview">
          <img v-if="draftLogo || serverLogo" :src="draftLogo || serverLogo" alt="Logo preview" />
          <span v-else class="hint">No logo</span>
        </div>
        <div class="logo-actions">
          <button
            type="button"
            class="secondary"
            :disabled="logoBusy"
            @click="fileInput?.click()"
          >
            {{ logoBusy ? 'Reading…' : draftLogo ? 'Replace…' : 'Upload…' }}
          </button>
          <button v-if="draftLogo" type="button" class="link" @click="draftLogo = ''">
            Remove
          </button>
        </div>
        <input
          ref="fileInput"
          type="file"
          accept="image/*"
          hidden
          @change="pickLogo"
        />
        <p v-if="logoError" class="hint error">{{ logoError }}</p>
        <p class="hint">
          <template v-if="draftLogo">
            This device's own logo, instead of the server's. Remove it to use the server's.
          </template>
          <template v-else-if="serverLogo">The server's logo, shown on all devices.</template>
          <template v-else>
            For all devices, put <code>logo.png</code> (or .svg, .webp, .jpg) in
            <code>/etc/edinbark-client/</code> on the server.
          </template>
          An upload here is for this device only.
        </p>
      </div>

      <div class="sheet-actions">
        <button type="button" class="link" @click="emit('close')">Cancel</button>
        <button type="submit" class="primary">Save</button>
      </div>
    </form>
  </div>
</template>
