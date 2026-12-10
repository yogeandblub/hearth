// Explains why the agent picked a recipe. Every reason is computed from data,
// so the same logic keeps working when the real agent replaces the mock data.
import { pantry, recipeById } from '../data/mock'
import type { Household, Recipe, Week } from '../data/types'
import { coverage } from './coverage'
import { isAre } from './text'

/** Recipes the household said never to plan, by tag or ingredient */
export const avoided = (r: Recipe, h: Household) =>
  r.tags.some((t) => h.profile.avoid.includes(t)) || r.ingredients.some((i) => h.profile.avoid.includes(i.key))

export type ReasonKind = 'expiring' | 'busy' | 'taste' | 'similar' | 'deal' | 'pantry'
export interface Reason {
  kind: ReasonKind
  text: string
}

/**
 * How alike two recipes are, from 0 (nothing in common) to 1 (the same dish).
 * Used to say "picked because it's like X, which you rated 5".
 *
 * TODO(you): decide what "similar" means for this household.
 * Inputs you can use: a.tags / b.tags, a.ingredients / b.ingredients (by .key),
 * a.minutes / b.minutes.
 */
export function similarity(a: Recipe, b: Recipe): number {
  void a
  void b
  return 0
}

const SIMILAR_ENOUGH = 0.5
const DAY_NAMES = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']

export function whyPicked(recipe: Recipe, week: Week, dayIndex: number, h: Household): Reason[] {
  const { profile } = h
  const reasons: Reason[] = []
  const cov = coverage(recipe)

  // Uses food that's about to expire
  const expiring = recipe.ingredients
    .map((ing) => pantry[ing.key])
    .filter((p) => p?.expiresInDays !== undefined && p.expiresInDays <= 3)
  if (expiring.length) {
    const names = expiring.map((p) => p!.name.toLowerCase()).join(' and ')
    reasons.push({ kind: 'expiring', text: `Uses the ${names} before it goes off.` })
  }

  // Fits a busy night
  if (h.busy[week].includes(dayIndex) && recipe.minutes <= profile.busyMinutes) {
    reasons.push({ kind: 'busy', text: `${DAY_NAMES[dayIndex]} is a busy night, and this takes ${recipe.minutes} minutes.` })
  }

  // Close to something the household loved
  const loved = Object.entries(profile.ratings)
    .filter(([id, stars]) => stars >= 4 && id !== recipe.id)
    .map(([id, stars]) => ({ r: recipeById(id)!, stars, score: similarity(recipe, recipeById(id)!) }))
    .filter((x) => x.score >= SIMILAR_ENOUGH)
    .sort((x, y) => y.score - x.score)[0]
  if (loved) {
    reasons.push({ kind: 'similar', text: `Similar to ${loved.r.name.toLowerCase()}, which you rated ${loved.stars} out of 5.` })
  } else if (profile.ratings[recipe.id] >= 4) {
    reasons.push({ kind: 'similar', text: `You rated this ${profile.ratings[recipe.id]} out of 5.` })
  }

  // Matches stated tastes
  const liked = recipe.tags.filter((t) => profile.likes.includes(t))
  if (liked.length) {
    reasons.push({ kind: 'taste', text: `Matches what you like: ${liked.join(', ')}.` })
  }

  // Mostly from the pantry, or a missing item is on sale
  if (cov.missing.length === 0) {
    reasons.push({ kind: 'pantry', text: 'Everything is already in your kitchen.' })
  }
  const onSale = cov.missing.find((m) => m.deal)
  if (onSale?.deal) {
    reasons.push({ kind: 'deal', text: `${isAre(onSale.name)} ${onSale.deal.save} at ${onSale.deal.store}.` })
  }

  return reasons
}
