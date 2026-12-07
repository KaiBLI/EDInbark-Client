<script setup lang="ts">
import type { DirectoryEnsemble } from '../api/types'
import { ensembleLabel, stationsOf } from '../state/stations'

defineProps<{ ensembles: DirectoryEnsemble[] }>()
defineEmits<{ select: [ensemble: DirectoryEnsemble] }>()
</script>

<template>
  <ul class="list">
    <li v-for="e in ensembles" :key="`${e.host}:${e.port}`">
      <button class="row" @click="$emit('select', e)">
        <span class="row-main">
          <span class="row-title">{{ ensembleLabel(e) }}</span>
          <span class="row-sub">{{ stationsOf(e).length }} services · {{ e.host }}:{{ e.port }}</span>
        </span>
        <span class="chevron" aria-hidden="true">›</span>
      </button>
    </li>
  </ul>
  <p v-if="!ensembles.length" class="notice">No ensembles found by the server.</p>
</template>
