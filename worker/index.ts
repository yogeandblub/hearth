/**
 * The site's server. Cloudflare serves the built app straight from static assets; only /api/*
 * reaches this code (see runWorkerFirst in cloudflare.config.ts). POST /api/chat forwards the
 * conversation to OpenAI with a key the browser never sees. Locally, `npm run dev` runs this same
 * Worker inside Vite and reads OPENAI_API_KEY from .env.local.
 */
interface Env { OPENAI_API_KEY: string; OPENAI_MODEL: string; OPENAI_REASONING_EFFORT: string; ASSETS: Fetcher }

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

    const { instructions, input } = toResponsesInput(parsed.messages.slice(-MAX_MESSAGES) as ChatMessage[])
    const upstream = await fetch('https://api.openai.com/v1/responses', {
      method: 'POST',
      headers: { Authorization: `Bearer ${env.OPENAI_API_KEY}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        model: env.OPENAI_MODEL,
        instructions,
        input,
        tools: (parsed.tools as ChatTool[] | undefined)?.map(toResponsesTool),
        reasoning: { effort: env.OPENAI_REASONING_EFFORT },
        max_output_tokens: MAX_OUTPUT_TOKENS,
        // Don't keep conversations on OpenAI's side; each request carries the full history anyway
        store: false,
      }),
    })
    const data = await upstream.json() as { output?: OutputItem[]; error?: { message?: string } }
    if (!upstream.ok || !data.output) return reply(upstream.status === 200 ? 502 : upstream.status, { error: data.error?.message ?? 'OpenAI request failed' })
    return reply(200, toChatMessage(data.output))
  },
}

/*
 * The browser (src/lib/llm.ts) speaks the Chat Completions shape: { messages, tools } in,
 * { content, tool_calls } out. Current OpenAI models only take function tools through the Responses
 * API, so this Worker translates both ways and the client never has to know.
 */
interface ChatToolCall { id: string; type: 'function'; function: { name: string; arguments: string } }
interface ChatMessage { role: 'system' | 'user' | 'assistant' | 'tool'; content: string | null; tool_calls?: ChatToolCall[]; tool_call_id?: string }
interface ChatTool { type: 'function'; function: { name: string; description?: string; parameters?: object } }
type OutputItem =
  | { type: 'message'; content: { type: string; text?: string }[] }
  | { type: 'function_call'; call_id: string; name: string; arguments: string }
  | { type: string }

function toResponsesInput(messages: ChatMessage[]) {
  const instructions = messages.filter(m => m.role === 'system').map(m => m.content).join('\n\n') || undefined
  const input = messages.filter(m => m.role !== 'system').flatMap((m): object[] => {
    if (m.role === 'tool') return [{ type: 'function_call_output', call_id: m.tool_call_id, output: m.content ?? '' }]
    const calls = (m.tool_calls ?? []).map(c => ({ type: 'function_call', call_id: c.id, name: c.function.name, arguments: c.function.arguments }))
    return [...(m.content ? [{ role: m.role, content: m.content }] : []), ...calls]
  })
  return { instructions, input }
}

// strict: false because the app's schemas leave most fields optional, which strict mode doesn't allow
const toResponsesTool = (t: ChatTool) => ({ type: 'function', name: t.function.name, description: t.function.description, parameters: t.function.parameters, strict: false })

function toChatMessage(output: OutputItem[]) {
  const text = output.flatMap(o => o.type === 'message' && 'content' in o ? o.content.filter(c => c.type === 'output_text').map(c => c.text ?? '') : []).join('')
  const tool_calls: ChatToolCall[] = output.flatMap(o => o.type === 'function_call' && 'call_id' in o
    ? [{ id: o.call_id, type: 'function' as const, function: { name: o.name, arguments: o.arguments } }] : [])
  return { content: text || null, ...(tool_calls.length ? { tool_calls } : {}) }
}
