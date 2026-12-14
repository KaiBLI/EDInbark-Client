import { computed, ref, watch } from 'vue'
import { Api } from '../api/client'

const SERVER_KEY = 'edinbark-client:server'
const LOGO_KEY = 'edinbark-client:logo'

/** EDInbark server URL. Empty: the server this web app is served from */
export const serverUrl = ref(localStorage.getItem(SERVER_KEY) ?? '')

watch(serverUrl, (url) => localStorage.setItem(SERVER_KEY, url.trim()))

export const api = computed(() => new Api(serverUrl.value))

/** Logo uploaded on this device, as a data URL. Empty: none. Overrides the server's */
export const logo = ref(localStorage.getItem(LOGO_KEY) ?? '')

/**
 * Logo for all devices, served next to the web app at `logo` (see deploy/caddyfile.sh).
 * From the page's own server, not the EDInbark server URL. Empty until it has loaded,
 * and when there is none.
 */
export const serverLogo = ref('')
{
  const url = new URL('logo', document.baseURI).href
  const img = new Image()
  img.onload = () => (serverLogo.value = url)
  img.src = url
}

/** The logo shown at the top of the page: this device's, else the server's */
export const shownLogo = computed(() => logo.value || serverLogo.value)

/** Stores the logo; false if the browser's storage is full */
export function saveLogo(dataUrl: string): boolean {
  try {
    if (dataUrl) localStorage.setItem(LOGO_KEY, dataUrl)
    else localStorage.removeItem(LOGO_KEY)
  } catch {
    return false
  }
  logo.value = dataUrl
  return true
}

const LOGO_MAX_W = 960
const LOGO_MAX_H = 240

/**
 * Reads an image file and scales it down to at most LOGO_MAX_W x LOGO_MAX_H (enough
 * for the header on high-density screens), as PNG so transparency is kept.
 */
export async function logoFromFile(file: File): Promise<string> {
  if (!file.type.startsWith('image/')) throw new Error('Not an image file')
  const url = URL.createObjectURL(file)
  try {
    const img = new Image()
    img.src = url
    try {
      await img.decode()
    } catch {
      throw new Error('This image format cannot be read by the browser')
    }
    // SVGs without a size decode as 0 x 0 in some browsers
    const w0 = img.naturalWidth || LOGO_MAX_W
    const h0 = img.naturalHeight || LOGO_MAX_H
    const scale = Math.min(1, LOGO_MAX_W / w0, LOGO_MAX_H / h0)
    const canvas = document.createElement('canvas')
    canvas.width = Math.max(1, Math.round(w0 * scale))
    canvas.height = Math.max(1, Math.round(h0 * scale))
    const ctx = canvas.getContext('2d')
    if (!ctx) throw new Error('Cannot process the image')
    ctx.drawImage(img, 0, 0, canvas.width, canvas.height)
    return canvas.toDataURL('image/png')
  } finally {
    URL.revokeObjectURL(url)
  }
}
