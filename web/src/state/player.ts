// Playback: one <audio> element playing the server's AAC stream, plus the
// service's live events (DL, slideshow) and the Media Session (lock screen).

import { reactive, readonly } from 'vue'
import type { DynamicLabel, Status } from '../api/types'
import { api } from './settings'
import { sameStation, type Station } from './stations'

const RETRY_MIN_MS = 1_000
const RETRY_MAX_MS = 30_000

const state = reactive({
  station: null as Station | null,
  /** the list next / previous step through */
  stations: [] as Station[],
  /** the user wants audio: keeps retrying until stopped */
  active: false,
  playing: false,
  buffering: false,
  error: null as string | null,
  dl: null as DynamicLabel | null,
  slideUrl: null as string | null,
  source: null as Status | null,
})

const audio = new Audio()
audio.preload = 'none'

let events: EventSource | null = null
let retryTimer: ReturnType<typeof setTimeout> | undefined
let retryDelay = RETRY_MIN_MS

// --- audio element ---------------------------------------------------------

audio.addEventListener('playing', () => {
  state.playing = true
  state.buffering = false
  state.error = null
  retryDelay = RETRY_MIN_MS
  setPlaybackState('playing')
})

audio.addEventListener('waiting', () => {
  state.buffering = true
})

const onStreamLost = () => {
  if (!state.active) return
  state.playing = false
  state.buffering = true
  state.error = 'Connection lost, reconnecting…'
  clearTimeout(retryTimer)
  retryTimer = setTimeout(startAudio, retryDelay)
  retryDelay = Math.min(retryDelay * 2, RETRY_MAX_MS)
}

audio.addEventListener('error', onStreamLost)
audio.addEventListener('ended', onStreamLost)

// paused by the system (e.g. headphones unplugged, another app took audio).
// Changing `src` can fire `pause` too: ignored shortly after a change
let srcChangedAt = 0
audio.addEventListener('pause', () => {
  if (state.active && performance.now() - srcChangedAt > 1_000) stop()
})

function startAudio() {
  const s = state.station
  if (!s) return
  clearTimeout(retryTimer)
  // a live stream is always (re)connected, never resumed from an old buffer
  srcChangedAt = performance.now()
  audio.src = api.value.streamUrl(s.host, s.port, s.sid)
  state.buffering = true
  audio.play().catch((e: unknown) => {
    // superseded by a newer src (next station, retry): not an error
    if (e instanceof DOMException && e.name === 'AbortError') return
    // e.g. autoplay blocked: needs a user gesture
    state.active = false
    state.buffering = false
    state.error = e instanceof Error ? e.message : String(e)
  })
}

function stopAudio() {
  clearTimeout(retryTimer)
  audio.removeAttribute('src')
  audio.load()
  state.playing = false
  state.buffering = false
}

// --- events (DL, SLS) --------------------------------------------------------

function openEvents(s: Station) {
  closeEvents()
  events = api.value.serviceEvents(s.host, s.port, s.sid, {
    status: (status) => (state.source = status),
    dl: (dl) => {
      state.dl = dl
      updateMetadata()
    },
    sls: (slide) => {
      state.slideUrl = api.value.slideUrl(s.host, s.port, s.sid, slide.md5)
      updateMetadata()
    },
  })
}

function closeEvents() {
  events?.close()
  events = null
}

// --- public ------------------------------------------------------------------

export function play(station?: Station, stations?: Station[]) {
  if (stations) state.stations = stations
  if (station && !sameStation(station, state.station)) {
    state.station = station
    state.dl = null
    state.slideUrl = null
    state.source = null
    openEvents(station)
  } else if (!events && state.station) {
    openEvents(state.station)
  }
  if (!state.station) return

  state.active = true
  state.error = null
  retryDelay = RETRY_MIN_MS
  updateMetadata()
  startAudio()
}

export function stop() {
  state.active = false
  stopAudio()
  closeEvents()
  setPlaybackState('paused')
}

export function toggle() {
  if (state.active) stop()
  else play()
}

function step(delta: number) {
  const list = state.stations
  if (!list.length) return
  const i = list.findIndex((s) => sameStation(s, state.station))
  play(list[(i + delta + list.length) % list.length])
}

export const next = () => step(1)
export const previous = () => step(-1)

export const player = readonly(state)

// --- Media Session (lock screen, headset buttons) -----------------------------

/** DL+ title / artist if signalled, the plain DL text otherwise */
export function nowPlaying(): { title: string; artist: string } {
  const s = state.station
  const dl = state.dl
  const tag = (kind: string) => dl?.dl_plus?.find((t) => t.kind === kind)?.value
  const title = tag('ITEM_TITLE')
  const artist = tag('ITEM_ARTIST')
  if (title) return { title, artist: artist ?? s?.label ?? '' }
  return { title: dl?.label || s?.label || '', artist: dl?.label ? (s?.label ?? '') : (s?.ensembleLabel ?? '') }
}

function updateMetadata() {
  if (!('mediaSession' in navigator) || !state.station) return
  const { title, artist } = nowPlaying()
  navigator.mediaSession.metadata = new MediaMetadata({
    title,
    artist,
    album: state.station.ensembleLabel,
    artwork: state.slideUrl
      ? [{ src: state.slideUrl }]
      : [{ src: new URL('icon.svg', document.baseURI).href, type: 'image/svg+xml', sizes: '512x512' }],
  })
}

function setPlaybackState(s: MediaSessionPlaybackState) {
  if ('mediaSession' in navigator) navigator.mediaSession.playbackState = s
}

if ('mediaSession' in navigator) {
  const handlers: [MediaSessionAction, () => void][] = [
    ['play', () => play()],
    ['pause', stop],
    ['stop', stop],
    ['nexttrack', next],
    ['previoustrack', previous],
  ]
  for (const [action, handler] of handlers) {
    try {
      navigator.mediaSession.setActionHandler(action, handler)
    } catch {
      // action not supported by this browser
    }
  }
}
