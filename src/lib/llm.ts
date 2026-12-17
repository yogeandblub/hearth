// The real agent: an OpenAI model behind /api/chat (see vite.config.ts), given the household,
// the plan, the pantry and the recipe book, plus tools that turn its decisions into app actions.
// Anything that changes the plan or spends money comes back as a card the user confirms;
// only what it learns about the household is saved straight away, and shown as a "learned" card.
import { avoidOptions, deals, pantry, recipeById, recipes, tasteOptions } from '../data/mock'
import type { Household, PlannedMeal, Profile, Slot, Week } from '../data/types'
import type { Card, Message } from '../state/store'
import { coverage } from './coverage'
import { longDate, dateFor, todayIndex } from './dates'

// Served by worker/index.ts, both in `npm run dev` and by Grandma's Cloudflare API Worker
const ENDPOINT = '/api/chat'
const DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']

/**
 * Who the agent is and how it gets to know the household. This is the voice of the product:
 * onboarding only asks who's eating and which meals, so everything else comes from this conversation.
 */
const PERSONA = `You are Grandma, the warm, practical kitchen agent inside Hearth, a meal-planning app. You plan the household's meals each week, keep the grocery list, and find coupons. The household approves anything that changes the plan or spends money.

Onboarding was kept short on purpose, so getting to know the household is your job. Early on, ask one easy question at a time (never a list of questions) about: what they love to eat, what they avoid or are allergic to, who is at the table (kids, picky eaters), how much time they have on weeknights, and their grocery budget. Weave questions into normal help rather than interrogating. Whenever they tell you something lasting about themselves, call update_profile right away.

Keep replies short: one to three sentences, plain words, no emoji, no markdown. Only suggest recipes from the recipe book, by id. Always write a reply to the user, even when you call tools.`

const tools = [
  {
    type: 'function',
    function: {
      name: 'update_profile',
      description: 'Save something lasting you learned about the household. Lists are merged with what is already known.',
      parameters: {
        type: 'object',
        properties: {
          add_likes: { type: 'array', items: { type: 'string', enum: tasteOptions } },
          add_avoid: { type: 'array', items: { type: 'string', enum: avoidOptions }, description: 'Ingredients or styles never to plan' },
          remove_likes: { type: 'array', items: { type: 'string' } },
          remove_avoid: { type: 'array', items: { type: 'string' } },
          loved_recipes: { type: 'array', items: { type: 'string', enum: recipes.map((r) => r.id) } },
          busy_minutes: { type: 'number', description: 'Longest cook time on a busy night' },
          busy_days: { type: 'array', items: { type: 'integer', minimum: 0, maximum: 6 }, description: 'Busy weeknights every week, 0 = Monday. Replaces the current list.' },
          budget: { type: 'number', description: 'Weekly grocery budget in dollars' },
          people: { type: 'integer' },
          notes: { type: 'array', items: { type: 'string' }, description: 'Other lasting facts in a few words, e.g. "cooks for a toddler", "loves spicy food"' },
        },
      },
    },
  },
  {
    type: 'function',
    function: {
      name: 'suggest_recipes',
      description: 'Show recipe cards from the recipe book.',
      parameters: { type: 'object', properties: { recipe_ids: { type: 'array', items: { type: 'string', enum: recipes.map((r) => r.id) } }, note: { type: 'string' } }, required: ['recipe_ids'] },
    },
  },
  {
    type: 'function',
    function: {
      name: 'propose_swap',
      description: 'Offer replacements for one meal in the plan. The user picks one.',
      parameters: {
        type: 'object',
        properties: {
          week: { type: 'string', enum: ['this', 'next'] },
          day: { type: 'integer', minimum: 0, maximum: 6, description: '0 = Monday' },
          slot: { type: 'string', enum: ['Breakfast', 'Lunch', 'Dinner'] },
          recipe_ids: { type: 'array', items: { type: 'string', enum: recipes.map((r) => r.id) } },
        },
        required: ['week', 'day', 'slot', 'recipe_ids'],
      },
    },
  },
  {
    type: 'function',
    function: {
      name: 'propose_list_add',
      description: 'Offer to add items to the grocery list.',
      parameters: { type: 'object', properties: { items: { type: 'array', items: { type: 'string' } } }, required: ['items'] },
    },
  },
  { type: 'function', function: { name: 'propose_approve_next_week', description: 'Offer the button to approve next week\'s plan.', parameters: { type: 'object', properties: {} } } },
]

function context(weeks: Record<Week, PlannedMeal[][]>, nextApproved: boolean, h: Household) {
  const week = (w: Week) => weeks[w].map((meals, d) =>
    `${DAYS[d]}${h.busy[w].includes(d) ? ' (busy)' : ''}: ${meals.map((m) => `${m.slot} ${m.recipeId}`).join(', ') || 'nothing'}`).join('\n')
  const book = recipes.map((r) => `${r.id}: ${r.name}, ${r.minutes} min, tags ${r.tags.join('/')}, missing ${coverage(r).missing.map((m) => m.name).join('/') || 'nothing'}`).join('\n')
  const soon = Object.values(pantry).filter((p) => (p.expiresInDays ?? 99) <= 3).map((p) => `${p.name} (${p.expiresInDays} days)`).join(', ')
  return `Today is ${longDate(dateFor(todayIndex()))} (day ${todayIndex()}, 0 = Monday).

Household: ${JSON.stringify(h.profile)}

This week:
${week('this')}

Next week (${nextApproved ? 'approved' : 'draft, waiting for approval'}):
${week('next')}

Use soon: ${soon}
Deals: ${deals.map((d) => `${d.key} ${d.save} at ${d.store}`).join(', ')}

Recipe book:
${book}`
}

interface ToolCall { id: string; type: 'function'; function: { name: string; arguments: string } }
interface Reply { content?: string | null; tool_calls?: ToolCall[]; error?: string }

/** Ask the model. Returns the agent's message, plus profile changes to save. Throws if the server isn't there. */
export async function askAgent(history: Message[], weeks: Record<Week, PlannedMeal[][]>, nextApproved: boolean, h: Household): Promise<{ message: Message; patch: Partial<Profile> | null }> {
  const messages = [
    { role: 'system', content: `${PERSONA}\n\n${context(weeks, nextApproved, h)}` },
    ...history.slice(-16).map((m) => ({ role: m.from === 'you' ? 'user' : 'assistant', content: m.text })),
  ]
  const post = async (body: object) => {
    const res = await fetch(ENDPOINT, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) })
    const r = await res.json() as Reply
    if (!res.ok) throw new Error(r.error ?? `Agent unavailable (${res.status})`)
    return r
  }
  const reply = await post({ messages, tools })
  // Models sometimes answer with tool calls only. Report the calls back and ask for the reply to the user.
  if (!reply.content?.trim() && reply.tool_calls?.length) {
    const followUp = await post({
      messages: [
        ...messages,
        { role: 'assistant', content: null, tool_calls: reply.tool_calls },
        ...reply.tool_calls.map((c) => ({ role: 'tool', tool_call_id: c.id, content: c.function.name.startsWith('propose') || c.function.name === 'suggest_recipes' ? 'Shown to the user as cards they can tap.' : 'Saved.' })),
      ],
    })
    reply.content = followUp.content
  }

  const cards: Card[] = []
  let patch: Partial<Profile> | null = null
  const p = h.profile
  for (const call of reply.tool_calls ?? []) {
    const a = JSON.parse(call.function.arguments || '{}')
    switch (call.function.name) {
      case 'update_profile': {
        const merge = (base: string[], add?: string[], remove?: string[]) => [...new Set([...base, ...(add ?? [])])].filter((x) => !(remove ?? []).includes(x))
        patch = {
          ...(patch ?? {}),
          likes: merge(p.likes, a.add_likes, a.remove_likes),
          avoid: merge(p.avoid, a.add_avoid, a.remove_avoid),
          ratings: { ...p.ratings, ...Object.fromEntries((a.loved_recipes ?? []).map((id: string) => [id, 5])) },
          notes: [...new Set([...p.notes, ...(a.notes ?? [])])],
          ...(a.busy_minutes ? { busyMinutes: a.busy_minutes } : {}),
          ...(a.busy_days ? { busyDays: a.busy_days } : {}),
          ...(a.budget ? { budget: a.budget } : {}),
          ...(a.people ? { people: a.people } : {}),
        }
        const facts = [
          ...(a.add_likes ?? []).map((x: string) => `Likes ${x.replace(/-/g, ' ')}`),
          ...(a.add_avoid ?? []).map((x: string) => `Avoids ${x.replace(/-/g, ' ')}`),
          ...(a.loved_recipes ?? []).map((id: string) => `Loves ${recipeById(id)?.name.toLowerCase()}`),
          ...(a.busy_minutes ? [`Busy nights: ${a.busy_minutes} minutes at most`] : []),
          ...(a.busy_days ? [`Busy on ${a.busy_days.map((d: number) => DAYS[d]).join(', ')}`] : []),
          ...(a.budget ? [`Budget $${a.budget} a week`] : []),
          ...(a.people ? [`Cooking for ${a.people}`] : []),
          ...(a.notes ?? []),
        ]
        if (facts.length) cards.push({ type: 'learned', facts })
        break
      }
      case 'suggest_recipes':
        (a.recipe_ids as string[]).filter(recipeById).slice(0, 3).forEach((id) => cards.push({ type: 'recipe', recipeId: id, week: 'this', day: todayIndex(), note: a.note }))
        break
      case 'propose_swap':
        (a.recipe_ids as string[]).filter(recipeById).slice(0, 3).forEach((id) =>
          cards.push({ type: 'swap', recipeId: id, week: a.week as Week, day: a.day, slot: a.slot as Slot }))
        break
      case 'propose_list_add':
        cards.push({ type: 'list-add', items: a.items })
        break
      case 'propose_approve_next_week':
        if (!nextApproved) cards.push({ type: 'approve-week' })
        break
    }
  }
  const text = reply.content?.trim() || (cards.length ? 'Here you go.' : 'Sorry, I lost my train of thought. Could you say that again?')
  return { message: { id: crypto.randomUUID(), from: 'agent', text, cards }, patch }
}
