// Rule-based stand-in for the agent. It understands a handful of requests and answers with
// action cards built from the same planning logic the app uses. A real model can replace
// respond() later without changing the chat UI.
import { avoidOptions, pantry, recipeById, recipes, tasteOptions } from '../data/mock'
import type { Household, PlannedMeal, Profile, Slot, Week } from '../data/types'
import type { Card, Message } from '../state/store'
import { coverage } from './coverage'
import { todayIndex } from './dates'
import { alternatives, isEditable, money, weekGroceries } from './plan'
import { avoided } from './why'

interface Context {
  weeks: Record<Week, PlannedMeal[][]>
  nextApproved: boolean
  household: Household
}

const DAYS = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']
const DAY_LABEL = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']

/** Finds "thursday", "thu", "tomorrow", "tonight", "next friday" in the text */
function findDay(t: string): { week: Week; day: number } | null {
  const today = todayIndex()
  if (/\b(today|tonight)\b/.test(t)) return { week: 'this', day: today }
  if (/\btomorrow\b/.test(t)) return today === 6 ? { week: 'next', day: 0 } : { week: 'this', day: today + 1 }
  const idx = DAYS.findIndex((d) => new RegExp(`\\b${d.slice(0, 3)}(${d.slice(3)})?\\b`).test(t))
  if (idx < 0) return null
  const next = /\bnext\b/.test(t) || idx < today
  return { week: next ? 'next' : 'this', day: idx }
}

const findSlot = (t: string): Slot =>
  /breakfast|morning/.test(t) ? 'Breakfast' : /lunch/.test(t) ? 'Lunch' : 'Dinner'

const say = (text: string, cards?: Card[]): Message => ({ id: crypto.randomUUID(), from: 'agent', text, cards })
const when = (week: Week, day: number) =>
  week === 'this' && day === todayIndex() ? 'today' : `${week === 'next' ? 'next ' : 'on '}${DAY_LABEL[day]}`
const and = (xs: string[]) => (xs.length < 2 ? xs.join('') : `${xs.slice(0, -1).join(', ')} and ${xs[xs.length - 1]}`)

/**
 * Picks up simple facts about the household when the model isn't available:
 * "I love lemon and pasta", "no mushrooms", "allergic to eggs", "20 minutes on weeknights", "budget is $80".
 */
export function learn(input: string, p: Profile): { message: Message; patch: Partial<Profile> } | null {
  const t = input.toLowerCase()
  const word = (k: string) => new RegExp(`\\b${k.replace(/-/g, '[ -]')}s?\\b`).test(t)
  const negative = /\b(no|don'?t|do not|hate|avoid|allergic|can'?t|never|not a fan)\b/.test(t)
  const positive = /\b(love|like|enjoy|fan of|favou?rite|into)\b/.test(t)
  const likes = positive && !negative ? tasteOptions.filter(word) : []
  const avoid = negative ? avoidOptions.filter(word) : []
  const minutes = t.match(/(\d{2})\s*min/)?.[1]
  const budget = t.match(/\$\s?(\d{2,3})|(\d{2,3})\s*(?:dollars|bucks)/)
  const patch: Partial<Profile> = {}
  const facts: string[] = []
  if (likes.length) { patch.likes = [...new Set([...p.likes, ...likes])]; facts.push(...likes.map((x) => `Likes ${x.replace(/-/g, ' ')}`)) }
  if (avoid.length) { patch.avoid = [...new Set([...p.avoid, ...avoid])]; facts.push(...avoid.map((x) => `Avoids ${x.replace(/-/g, ' ')}`)) }
  if (minutes && /busy|weeknight|week night|night|time|cook/.test(t)) { patch.busyMinutes = Number(minutes); facts.push(`Busy nights: ${minutes} minutes at most`) }
  if (budget && /budget|spend|week/.test(t)) { patch.budget = Number(budget[1] ?? budget[2]); facts.push(`Budget $${patch.budget} a week`) }
  if (!facts.length) return null
  const next = !p.likes.length && !patch.likes ? 'What do you love to eat?'
    : !p.avoid.length && !patch.avoid ? 'Anything you avoid or are allergic to?'
      : !patch.busyMinutes && p.busyMinutes === 30 ? 'How many minutes can you cook on a busy weeknight?'
        : 'I\'ve redrafted next week with that in mind.'
  return { message: say(`Got it. ${next}`, [{ type: 'learned', facts }]), patch }
}

export function respond(input: string, ctx: Context): Message {
  const t = input.toLowerCase()
  const today = todayIndex()

  // Approve next week
  if (/approve|looks good|sign off/.test(t)) {
    if (ctx.nextApproved) return say('Next week is already approved. Your list and coupons are ready.')
    const g = weekGroceries(ctx.weeks.next)
    return say(`Next week has ${ctx.weeks.next.filter((d) => d.some((m) => m.slot === 'Dinner')).length} dinners and about ${money(g.cost)} of groceries after ${money(g.saved)} in deals. Approve it?`, [{ type: 'approve-week' }])
  }

  // Swap a meal
  if (/swap|instead|something else|change|replace|don'?t want|not feeling/.test(t)) {
    const at = findDay(t) ?? { week: 'this' as Week, day: today }
    const slot = findSlot(t)
    if (!isEditable(at.week, at.day)) return say(`${DAY_LABEL[at.day]} has already happened, so there's nothing to swap.`)
    const meals = ctx.weeks[at.week][at.day]
    const current = meals.find((m) => m.slot === slot)
    const alts = alternatives(at.week, at.day, slot, meals, ctx.household)
    return say(
      `${current ? `Instead of ${recipeById(current.recipeId)!.name.toLowerCase()}` : `For ${slot.toLowerCase()}`} ${when(at.week, at.day)}, here are my best options:`,
      alts.map((a) => ({ type: 'swap', recipeId: a.recipe.id, week: at.week, day: at.day, slot, note: a.reasons[0]?.text })),
    )
  }

  // Add things to the grocery list
  const add = t.match(/add (.+?) to (?:my |the )?(?:grocery |shopping )?list/)
  if (add) {
    const items = add[1].split(/,| and /).map((s) => s.trim()).filter(Boolean)
    return say(`Add ${and(items)} to your list?`, [{ type: 'list-add', items }])
  }

  // Use up an ingredient, or cook with something specific
  const mentioned = Object.entries(pantry).find(([key, p]) =>
    t.includes(key.replace('-', ' ')) || t.includes(p.name.toLowerCase()) || t.includes(p.name.toLowerCase().replace(/s$/, '')))
  if (mentioned || /expir|use (it )?up|going off|use soon/.test(t)) {
    const keys = mentioned ? [mentioned[0]]
      : Object.entries(pantry).filter(([, p]) => (p.expiresInDays ?? 99) <= 3).map(([k]) => k)
    const matches = recipes
      .filter((r) => !avoided(r, ctx.household) && r.ingredients.some((i) => keys.includes(i.key)))
      .sort((a, b) => coverage(a).missing.length - coverage(b).missing.length)
      .slice(0, 3)
    const what = mentioned ? mentioned[1].name.toLowerCase() : and(keys.map((k) => pantry[k].name.toLowerCase()))
    if (!matches.length) return say(`I don't have a recipe that uses ${what} yet.`)
    return say(`These use ${what}, fewest missing ingredients first:`,
      matches.map((r) => ({ type: 'recipe', recipeId: r.id, week: 'this', day: today, note: coverage(r).missing.length ? `${coverage(r).missing.length} missing` : 'Everything is at home' })))
  }

  // Something quick
  if (/quick|fast|busy|tired|easy|lazy/.test(t)) {
    const quick = recipes.filter((r) => r.minutes <= 20 && !r.tags.includes('breakfast') && !avoided(r, ctx.household))
      .sort((a, b) => coverage(a).missing.length - coverage(b).missing.length || a.minutes - b.minutes).slice(0, 3)
    return say('Here are the quickest meals you can make with what you have:',
      quick.map((r) => ({ type: 'recipe', recipeId: r.id, week: 'this', day: today, note: `${r.minutes} minutes` })))
  }

  // What's missing / groceries
  if (/missing|grocer|shopping|buy|list/.test(t)) {
    const g = weekGroceries(ctx.weeks.this, today)
    if (!g.items.length) return say('You have everything for the rest of this week.')
    return say(`For the rest of this week you still need ${and(g.items.map((i) => i.name.toLowerCase()))}. That's about ${money(g.cost)}, with ${money(g.saved)} off from deals.`,
      [{ type: 'list-add', items: g.items.map((i) => i.name) }])
  }

  // What's planned
  const at = findDay(t)
  if (at || /dinner|lunch|breakfast|eat|cook|plan/.test(t)) {
    const target = at ?? { week: 'this' as Week, day: today }
    const asked = /breakfast|morning|lunch|dinner|tonight|supper/.test(t) ? findSlot(t) : null
    const meals = ctx.weeks[target.week][target.day].filter((m) => !asked || m.slot === asked)
    const what = asked ? asked.toLowerCase() : 'the plan'
    if (!meals.length) return say(`There's no ${what} planned ${when(target.week, target.day)} yet. Ask me to suggest something.`)
    return say(`Here's ${what} ${when(target.week, target.day)}:`,
      meals.map((m) => ({ type: 'recipe', recipeId: m.recipeId, week: target.week, day: target.day, slot: m.slot, note: m.slot })))
  }

  return say('I can swap a meal, find something quick, use up what\'s expiring, check what you still need to buy, or approve next week. Try one of the suggestions below.')
}

export const suggestions = [
  'I love lemon and pasta',
  'No mushrooms, please',
  '20 minutes on weeknights',
  "What's for dinner tonight?",
  'Swap Thursday dinner',
  'Use up the spinach',
  'Something quick',
  'What do I still need to buy?',
  'Approve next week',
]
