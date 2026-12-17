import { bindings, defineConfig } from 'cf/config'

import * as entrypoint from './worker/index.ts' with { type: 'cf-worker' }

// Grandma's API Worker. The web app is a local prototype and is not deployed here.
export default defineConfig({
  worker: {
    name: 'hearth',
    entrypoint,
    compatibilityDate: '2026-12-01',
    env: {
      // Value uploaded at deploy and kept by Cloudflare; never in this repo. Locally it comes from .env.local
      OPENAI_API_KEY: bindings.secret(),
      OPENAI_MODEL: bindings.text('gpt-6.2-sol'),
      // How hard the model thinks before replying: low keeps the chat quick. Options: low, medium, high, xhigh
      OPENAI_REASONING_EFFORT: bindings.text('low'),
    },
  },
})
