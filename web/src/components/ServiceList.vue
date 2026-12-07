<script setup lang="ts">
import { computed } from 'vue'
import type { DirectoryEnsemble } from '../api/types'
import { play, player } from '../state/player'
import { sameStation, stationsOf, type Station } from '../state/stations'

const props = defineProps<{ ensemble: DirectoryEnsemble }>()

const stations = computed(() => stationsOf(props.ensemble))

const isCurrent = (s: Station) => sameStation(s, player.station)
</script>

<template>
  <ul class="list">
    <li v-for="s in stations" :key="s.sid">
      <button
        class="row"
        :class="{ current: isCurrent(s) }"
        @click="play(s, stations)"
      >
        <span class="row-main">
          <span class="row-title">{{ s.label }}</span>
          <span class="row-sub">{{ s.format }}</span>
        </span>
        <span v-if="isCurrent(s) && player.playing" class="eq" aria-label="Playing">
          <i></i><i></i><i></i>
        </span>
      </button>
    </li>
  </ul>
  <p v-if="!stations.length" class="notice">No audio services in this ensemble.</p>
</template>
