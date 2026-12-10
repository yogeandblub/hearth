import { prices, recipeById, recipes } from '../data/mock'
import type { Household, PlannedMeal, Recipe, Slot, Week } from '../data/types'
import { coverage } from './coverage'
import { dateFor, todayIndex } from './dates'
import { avoided, whyPicked, type Reason } from './why'

export const SLOTS: Slot[] = ['Breakfast', 'Lunch', 'Dinner']

export const dateOf = (week: Week, day: number) => dateFor(day + (week === 'next' ? 7 : 0))

/** Days the user can still change: future days this week, every day next week */
export const isEditable = (week: Week, day: number) => week === 'next' || day >= todayIndex()

export const fitsSlot = (r: Recipe, slot: Slot) =>
  slot === 'Breakfast' ? r.tags.includes('breakfast')
    : slot === 'Lunch' ? r.tags.includes('lunch') || (r.minutes <= 15 && !r.tags.includes('breakfast'))
      : !r.tags.includes('breakfast') && !r.tags.includes('lunch')

/** How much the agent wants this recipe in this slot: one point per reason, plus one when nothing needs buying */
function score(r: Recipe, week: Week, day: number, h: Household) {
  const reasons: Reason[] = whyPicked(r, week, day, h)
  return { recipe: r, reasons, score: reasons.length + (coverage(r).missing.length === 0 ? 1 : 0) }
}

/** Recipes the agent may put in a slot on a given day: right kind of meal, nothing avoided, quick enough on busy nights */
function candidates(slot: Slot, week: Week, day: number, h: Household) {
  const busy = slot === 'Dinner' && h.busy[week].includes(day)
  return recipes.filter((r) => fitsSlot(r, slot) && !avoided(r, h) && (!busy || r.minutes <= h.profile.busyMinutes))
}

/** Other recipes the agent would put in this slot, best first */
export function alternatives(week: Week, day: number, slot: Slot, meals: PlannedMeal[], h: Household, count = 3) {
  const taken = new Set(meals.map((m) => m.recipeId))
  return candidates(slot, week, day, h)
    .filter((r) => !taken.has(r.id))
    .map((r) => score(r, week, day, h))
    .sort((a, b) => b.score - a.score || a.recipe.minutes - b.recipe.minutes)
    .slice(0, count)
}

/**
 * Drafts a week from the household's onboarding answers and busy nights.
 * Days before fromDay are copied from keep (meals already eaten stay as they were).
 * Dinners don't repeat within a week; breakfasts and lunches may repeat twice.
 */
export function draftWeek(week: Week, h: Household, fromDay = 0, keep: PlannedMeal[][] = []): PlannedMeal[][] {
  const used = new Map<string, number>()
  const days: PlannedMeal[][] = []
  for (let day = 0; day < 7; day++) {
    if (day < fromDay && keep[day]) {
      days.push(keep[day])
      keep[day].forEach((m) => used.set(m.recipeId, (used.get(m.recipeId) ?? 0) + 1))
      continue
    }
    const meals: PlannedMeal[] = []
    for (const slot of SLOTS.filter((s) => h.profile.meals.includes(s))) {
      const limit = slot === 'Dinner' ? 1 : 2
      const best = candidates(slot, week, day, h)
        .filter((r) => (used.get(r.id) ?? 0) < limit)
        .map((r) => score(r, week, day, h))
        // Rotate ties by day so the week doesn't feel repetitive
        .sort((a, b) => b.score - a.score || ((a.recipe.minutes + day * 7) % 13) - ((b.recipe.minutes + day * 7) % 13))[0]
      if (!best) continue
      meals.push({ slot, recipeId: best.recipe.id })
      used.set(best.recipe.id, (used.get(best.recipe.id) ?? 0) + 1)
    }
    days.push(meals)
  }
  return days
}

/** Everything the week still needs from the store, with estimated cost, deal savings and which meals need it */
export function weekGroceries(week: PlannedMeal[][], fromDay = 0) {
  const needed = new Map<string, { key: string; name: string; price: number; save: number; store?: string; deal?: string; for: string[] }>()
  week.slice(fromDay).flat().forEach((m) => {
    const r = recipeById(m.recipeId)!
    for (const ing of coverage(r).missing) {
      const item = needed.get(ing.key) ?? { key: ing.key, name: ing.name, price: prices[ing.key] ?? 3, save: ing.deal?.amount ?? 0, store: ing.deal?.store, deal: ing.deal?.save, for: [] }
      if (!item.for.includes(r.name)) item.for.push(r.name)
      needed.set(ing.key, item)
    }
  })
  const items = [...needed.values()]
  return {
    items,
    cost: items.reduce((s, i) => s + i.price - i.save, 0),
    saved: items.reduce((s, i) => s + i.save, 0),
  }
}

export const money = (n: number) => `$${n.toFixed(2).replace(/\.00$/, '')}`
