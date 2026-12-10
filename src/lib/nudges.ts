// The agent's proactive suggestions. Each one is computed from the plan, pantry, deals and
// calendar, and waits on Home for the household's OK before anything changes.
import { deals, pantry, recipeById } from '../data/mock'
import type { Approval, Household, PlannedMeal, Week } from '../data/types'
import { coverage } from './coverage'
import { todayIndex } from './dates'
import { alternatives } from './plan'
import { isAre } from './text'

const DAY = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']

export function nudges(weeks: Record<Week, PlannedMeal[][]>, h: Household, clipped: string[]): Approval[] {
  const out: Approval[] = []
  const today = todayIndex()

  // A long dinner on a night the calendar says is busy
  for (let day = today; day < 7; day++) {
    if (!h.busy.this.includes(day)) continue
    const dinner = weeks.this[day].find((m) => m.slot === 'Dinner')
    const r = dinner && recipeById(dinner.recipeId)
    if (!r || r.minutes <= h.profile.busyMinutes) continue
    const alt = alternatives('this', day, 'Dinner', weeks.this[day], h, 1)[0]
    if (!alt) continue
    out.push({
      id: `busy-${day}`,
      text: `${day === today ? 'Tonight' : `${DAY[day]} night`} looks busy. Swap the ${r.name.toLowerCase()} (${r.minutes} min) for ${alt.recipe.name.toLowerCase()} (${alt.recipe.minutes} min)?`,
      action: 'Swap it',
      effect: { week: 'this', day, slot: 'Dinner', recipeId: alt.recipe.id },
    })
  }

  // Something about to expire that no meal in the next two days uses
  const soon = weeks.this.slice(today, today + 2).flat().map((m) => recipeById(m.recipeId)!)
  const expiring = Object.entries(pantry).find(([key, p]) =>
    (p.expiresInDays ?? 99) <= 1 && !soon.some((r) => r.ingredients.some((i) => i.key === key)))
  const tomorrow = today + 1
  if (expiring && tomorrow < 7) {
    const [key, item] = expiring
    const later = weeks.this.slice(tomorrow + 1).flat().find((m) => recipeById(m.recipeId)!.ingredients.some((i) => i.key === key))
    if (later) {
      const r = recipeById(later.recipeId)!
      out.push({
        id: `expiring-${key}`,
        text: `The ${item.name.toLowerCase()} runs out after tomorrow. Move the ${r.name.toLowerCase()} up to tomorrow's ${later.slot.toLowerCase()}?`,
        action: 'Move it',
        effect: { week: 'this', day: tomorrow, slot: later.slot, recipeId: r.id },
      })
    }
  }

  // A deal on something the plan needs
  for (const week of ['this', 'next'] as Week[]) {
    const from = week === 'this' ? today : 0
    weeks[week].slice(from).forEach((meals, i) => meals.forEach((m) => {
      const r = recipeById(m.recipeId)!
      const deal = coverage(r).missing.map((x) => x.deal).find((d) => d && !clipped.includes(d.key))
      // At most two coupon suggestions, so plan changes stay visible
      if (!deal || out.some((a) => a.clip === deal.key) || out.filter((a) => a.clip).length >= 2) return
      out.push({
        id: `deal-${deal.key}`,
        text: `${isAre(r.ingredients.find((x) => x.key === deal.key)!.name)} ${deal.save} at ${deal.store}. Clip the coupon for the ${r.name.toLowerCase()} ${week === 'next' ? 'next ' : ''}${DAY[from + i]}?`,
        action: 'Clip it',
        clip: deal.key,
      })
    }))
  }

  return out.filter((a, i) => out.findIndex((b) => b.id === a.id) === i).slice(0, 4)
}

export const dealFor = (key: string) => deals.find((d) => d.key === key)
