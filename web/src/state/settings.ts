import { computed, ref, watch } from 'vue'
import { Api } from '../api/client'

const SERVER_KEY = 'edinbark-client:server'

/** EDInbark server URL. Empty: the server this web app is served from */
export const serverUrl = ref(localStorage.getItem(SERVER_KEY) ?? '')

watch(serverUrl, (url) => localStorage.setItem(SERVER_KEY, url.trim()))

export const api = computed(() => new Api(serverUrl.value))

// a logo uploaded on the device by an earlier version: no longer used
localStorage.removeItem('edinbark-client:logo')

/**
 * Logo for all devices, served next to the web app at `logo` (see deploy/caddyfile.sh).
 * From the page's own server, not the EDInbark server URL. Empty until it has loaded,
 * and when there is none.
 */
export const logo = ref('')
{
  const url = new URL('logo', document.baseURI).href
  const img = new Image()
  img.onload = () => (logo.value = url)
  img.src = url
}
