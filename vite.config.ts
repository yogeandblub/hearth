import { cloudflare } from '@cloudflare/vite-plugin'
import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// cloudflare() runs worker/index.ts inside the dev server (so /api/chat works locally with the key
// from .env.local) and builds the site as one Cloudflare Worker with static assets.
export default defineConfig({
  plugins: [react(), cloudflare()],
})
