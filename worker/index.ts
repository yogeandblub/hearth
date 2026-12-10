/**
 * The site's server. Cloudflare serves the built app straight from static assets; only /api/*
 * reaches this code (see runWorkerFirst in cloudflare.config.ts). POST /api/chat forwards the
 * conversation to OpenAI with a key the browser never sees. Locally, `npm run dev` runs this same
 * Worker inside Vite and reads OPENAI_API_KEY from .env.local.
 */
interface Env { OPENAI_API_KEY: string; OPENAI_MODEL: string; ASSETS: Fetcher }

// Guard rails so a public URL can't run up the OpenAI bill
const MAX_MESSAGES = 40
const MAX_BODY_BYTES = 60_000
const MAX_OUTPUT_TOKENS = 2000
// Per-instance throttle: best effort only (each Cloudflare instance keeps its own count)
const PER_MINUTE = 20
const hits = new Map<string, number[]>()

function throttled(ip: string): boolean {
  const now = Date.now()
  const recent = (hits.get(ip) ?? []).filter(t => now - t < 60_000)
  recent.push(now)
  hits.set(ip, recent)
  return recent.length > PER_MINUTE
}

export default {
  async fetch(req: Request, env: Env): Promise<Response> {
    const url = new URL(req.url)
    if (url.pathname !== '/api/chat') return env.ASSETS.fetch(req)

    const reply = (status: number, body: unknown) =>
      new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } })

    // Same address as the site, so no cross-site access is granted; also refuse posts that say they
    // come from another site (a browser always sends Origin on POST)
    const origin = req.headers.get('Origin')
    if (origin && origin !== url.origin) return reply(403, { error: 'Origin not allowed' })
    if (req.method !== 'POST') return reply(405, { error: 'POST only' })
    if (!env.OPENAI_API_KEY) return reply(503, { error: 'OPENAI_API_KEY is not set' })
    if (throttled(req.headers.get('CF-Connecting-IP') ?? 'unknown')) return reply(429, { error: 'Too many messages, try again in a minute' })

    const raw = await req.text()
    if (raw.length > MAX_BODY_BYTES) return reply(413, { error: 'Conversation too long' })
    let parsed: { messages?: unknown[]; tools?: unknown[] }
    try { parsed = JSON.parse(raw) } catch { return reply(400, { error: 'Bad JSON' }) }
    if (!Array.isArray(parsed.messages) || parsed.messages.length === 0) return reply(400, { error: 'messages required' })

    const upstream = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: { Authorization: `Bearer ${env.OPENAI_API_KEY}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        model: env.OPENAI_MODEL,
        messages: parsed.messages.slice(-MAX_MESSAGES),
        tools: parsed.tools,
        max_completion_tokens: MAX_OUTPUT_TOKENS,
      }),
    })
    const data = await upstream.json() as { choices?: { message: unknown }[]; error?: { message?: string } }
    if (!upstream.ok || !data.choices?.[0]) return reply(upstream.status === 200 ? 502 : upstream.status, { error: data.error?.message ?? 'OpenAI request failed' })
    return reply(200, data.choices[0].message)
  },
}
