import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// Dev server: proxies the API to an EDInbark server, so no server URL needs to be
// set in the app. e.g.  EDINBARK_SERVER=http://10.3.70.181:3001 npm run dev
const server = process.env.EDINBARK_SERVER ?? 'http://localhost:3001'

export default defineConfig({
  plugins: [vue()],
  // relative asset paths: the build works from any sub path
  base: './',
  server: {
    host: true,
    proxy: {
      '/ensembles': { target: server, changeOrigin: true },
      '/api': { target: server, changeOrigin: true },
    },
  },
})
