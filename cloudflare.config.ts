import { bindings, defineConfig } from 'cf/config'

import * as entrypoint from './worker/index.ts' with { type: 'cf-worker' }

// One Worker serves the whole site: the Vite build as static assets, plus /api/* in worker/index.ts
export default defineConfig({
  worker: {
    name: 'hearth',
    entrypoint,
    compatibilityDate: '2026-12-01',
    assets: {
      // Any unknown path (e.g. /recipe/lemony-pasta on refresh) gets index.html, so the router takes over
      notFoundHandling: 'single-page-application',
      runWorkerFirst: ['/api/*'],
    },
    env: {
      ASSETS: bindings.assets(),
      // Value uploaded at deploy and kept by Cloudflare; never in this repo. Locally it comes from .env.local
      OPENAI_API_KEY: bindings.secret(),
      OPENAI_MODEL: bindings.text('gpt-6.2-sol'),
      // How hard the model thinks before replying: low keeps the chat quick. Options: low, medium, high, xhigh
      OPENAI_REASONING_EFFORT: bindings.text('low'),
    },
  },
})
