<script setup lang="ts">
import { ref } from 'vue'
import { serverUrl } from '../state/settings'

const emit = defineEmits<{ close: [] }>()

const draft = ref(serverUrl.value)

function save() {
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
      <div class="sheet-actions">
        <button type="button" class="link" @click="emit('close')">Cancel</button>
        <button type="submit" class="primary">Save</button>
      </div>
    </form>
  </div>
</template>
