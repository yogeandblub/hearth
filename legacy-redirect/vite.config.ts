import { cloudflare } from '@cloudflare/vite-plugin'
import { defineConfig } from 'vite'

// Worker only, no pages: cloudflare() builds index.ts for `npx cf deploy`
export default defineConfig({
  plugins: [cloudflare()],
})
