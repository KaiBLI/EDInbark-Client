import { computed, ref, watch } from 'vue'
import { Api } from '../api/client'

const SERVER_KEY = 'edinbark-client:server'

/** EDInbark server URL. Empty: the server this web app is served from */
export const serverUrl = ref(localStorage.getItem(SERVER_KEY) ?? '')

watch(serverUrl, (url) => localStorage.setItem(SERVER_KEY, url.trim()))

export const api = computed(() => new Api(serverUrl.value))
