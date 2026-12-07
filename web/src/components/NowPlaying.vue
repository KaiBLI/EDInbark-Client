<script setup lang="ts">
import { computed, ref } from 'vue'
import { next, nowPlaying, player, previous, toggle } from '../state/player'

const expanded = ref(false)

const info = computed(() => nowPlaying())

// relative to the page: works when the app is hosted in a sub path
const iconUrl = new URL('icon.svg', document.baseURI).href

const statusText = computed(() => {
  if (player.error) return player.error
  if (player.source?.state === 'disconnected') return 'Server lost the broadcast source'
  if (player.buffering) return 'Connecting…'
  return player.station?.ensembleLabel ?? ''
})
</script>

<template>
  <section v-if="player.station" class="now-playing" :class="{ expanded }">
    <button class="np-summary" :aria-expanded="expanded" @click="expanded = !expanded">
      <span class="np-art">
        <img v-if="player.slideUrl" :src="player.slideUrl" alt="" />
        <img v-else :src="iconUrl" alt="" />
      </span>
      <span class="np-text">
        <span class="np-title">{{ player.station.label }}</span>
        <span class="np-sub">{{ player.dl?.label || statusText }}</span>
      </span>
    </button>

    <button
      class="play-btn"
      :aria-label="player.active ? 'Stop' : 'Play'"
      @click="toggle"
    >
      <span v-if="player.active && player.buffering" class="spinner" aria-hidden="true"></span>
      <span v-else aria-hidden="true">{{ player.active ? '■' : '▶' }}</span>
    </button>

    <div v-if="expanded" class="np-full">
      <div class="np-slide">
        <img v-if="player.slideUrl" :src="player.slideUrl" alt="Slideshow" />
        <div v-else class="np-slide-empty">No slideshow</div>
      </div>
      <h2>{{ info.title }}</h2>
      <p class="np-artist">{{ info.artist }}</p>
      <p class="np-status">{{ statusText }}</p>
      <div class="np-controls">
        <button class="icon-btn big" aria-label="Previous service" @click="previous">⏮</button>
        <button class="play-btn big" :aria-label="player.active ? 'Stop' : 'Play'" @click="toggle">
          {{ player.active ? '■' : '▶' }}
        </button>
        <button class="icon-btn big" aria-label="Next service" @click="next">⏭</button>
      </div>
      <p class="np-format">{{ player.station.format }}</p>
    </div>
  </section>
</template>
