import { cloudflare } from '@cloudflare/vite-plugin'
import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// cloudflare() runs Grandma's API Worker inside the local Vite server, so /api/chat uses the key
// from .env.local during prototype development. The web app itself is not deployed to Cloudflare.
export default defineConfig({
  plugins: [react(), cloudflare()],
})
