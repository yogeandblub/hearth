import { defineConfig } from 'cf/config'

import * as entrypoint from './index.ts' with { type: 'cf-worker' }

// Deployed once by hand from this folder (`npx cf deploy`); the GitHub workflow does not touch it
export default defineConfig({
  worker: {
    name: 'agent-grandma',
    entrypoint,
    compatibilityDate: '2026-12-01',
  },
})
