import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// GitHub Pages serves the site at /agent-grandma/; dev server stays at /
export default defineConfig(({ command }) => ({
  plugins: [react()],
  base: command === 'build' ? '/agent-grandma/' : '/',
}))
