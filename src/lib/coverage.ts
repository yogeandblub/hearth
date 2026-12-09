import { deals, pantry } from '../data/mock'
import type { Deal, Ingredient, Recipe } from '../data/types'

export interface Coverage {
  have: Ingredient[]
  missing: (Ingredient & { deal?: Deal })[]
}

export function coverage(recipe: Recipe): Coverage {
  const have: Ingredient[] = []
  const missing: Coverage['missing'] = []
  for (const ing of recipe.ingredients) {
    if (pantry[ing.key]) have.push(ing)
    else missing.push({ ...ing, deal: deals.find((d) => d.key === ing.key) })
  }
  return { have, missing }
}

export const coverageLabel = (c: Coverage) =>
  c.missing.length === 0 ? 'All at home' : `${c.missing.length} missing`
