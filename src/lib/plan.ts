import { prices, recipeById, recipes } from '../data/mock'
import type { PlannedMeal, Recipe, Slot, Week } from '../data/types'
import { coverage } from './coverage'
import { dateFor, todayIndex } from './dates'
import { whyPicked, type Reason } from './why'

export const dateOf = (week: Week, day: number) => dateFor(day + (week === 'next' ? 7 : 0))

/** Days the user can still change: future days this week, every day next week */
export const isEditable = (week: Week, day: number) => week === 'next' || day >= todayIndex()

const fitsSlot = (r: Recipe, slot: Slot) =>
  slot === 'Breakfast' ? r.tags.includes('breakfast')
    : slot === 'Lunch' ? r.tags.includes('lunch') || (r.minutes <= 15 && !r.tags.includes('breakfast'))
      : !r.tags.includes('breakfast') && !r.tags.includes('lunch')

/**
 * Other recipes the agent would put in this slot, best first.
 * Score = how many reasons the agent has to pick it, plus a bonus when nothing needs buying.
 */
export function alternatives(day: number, slot: Slot, meals: PlannedMeal[], count = 3) {
  const taken = new Set(meals.map((m) => m.recipeId))
  return recipes
    .filter((r) => fitsSlot(r, slot) && !taken.has(r.id))
    .map((r) => {
      const reasons: Reason[] = whyPicked(r, day)
      const allHome = coverage(r).missing.length === 0
      return { recipe: r, reasons, score: reasons.length + (allHome ? 1 : 0) }
    })
    .sort((a, b) => b.score - a.score || a.recipe.minutes - b.recipe.minutes)
    .slice(0, count)
}

/** Everything the week still needs from the store, with estimated cost and deal savings */
export function weekGroceries(week: PlannedMeal[][], fromDay = 0) {
  const needed = new Map<string, { name: string; price: number; save: number }>()
  week.slice(fromDay).flat().forEach((m) => {
    for (const ing of coverage(recipeById(m.recipeId)!).missing) {
      if (!needed.has(ing.key)) needed.set(ing.key, { name: ing.name, price: prices[ing.key] ?? 3, save: ing.deal?.amount ?? 0 })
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
