import type { CSSProperties } from 'react'
import { Link } from 'react-router-dom'
import type { Recipe, Slot, Week } from '../data/types'
import { coverage, coverageLabel } from '../lib/coverage'
import { Icon } from './Icon'

// Small stable number from a string, so each dish gets the same garnish and float timing every time
const seed = (s: string) => [...s].reduce((n, c) => (n * 31 + c.charCodeAt(0)) >>> 0, 7)

/**
 * Placeholder food art until real photos exist: a plate seen from above, filled with the dish's colour.
 * It floats slowly (the plate never tilts) and grows a little when its tile is hovered.
 */
export function FoodArt({ recipe, className = '' }: { recipe: Recipe; className?: string }) {
  const n = seed(recipe.id)
  const garnish = Array.from({ length: 3 + (n % 3) }, (_, i) => {
    const angle = ((n >> (i * 3)) % 360) + i * 97
    const dist = 12 + ((n >> (i * 2)) % 14)
    return { left: 50 + Math.cos(angle) * dist, top: 50 + Math.sin(angle) * dist, size: 7 + ((n >> i) % 6) }
  })
  return (
    <div className={`food-art ${className}`} style={{ '--tint': recipe.tint, '--delay': `${-(n % 5000)}ms` } as CSSProperties}>
      <div className="plate">
        <div className="plate__food">
          {garnish.map((g, i) => (
            <span key={i} className="plate__bit" style={{ left: `${g.left}%`, top: `${g.top}%`, width: `${g.size}%`, height: `${g.size}%` }} />
          ))}
        </div>
      </div>
    </div>
  )
}

export function CoverageChip({ recipe }: { recipe: Recipe }) {
  const c = coverage(recipe)
  return (
    <span className={`chip ${c.missing.length ? 'chip--missing' : 'chip--ok'}`}>
      <Icon name={c.missing.length ? 'tag' : 'check'} size={12} />
      {coverageLabel(c)}
    </span>
  )
}

export const recipeHref = (recipe: Recipe, day: number, slot: Slot, week: Week = 'this') =>
  `/recipe/${recipe.id}?day=${day}&slot=${slot}${week === 'next' ? '&week=next' : ''}`

/** Product-style tile: big plate, name and time along the bottom, a button that appears on hover */
export function MealTile({ recipe, day, slot }: { recipe: Recipe; day: number; slot: Slot }) {
  return (
    <Link to={recipeHref(recipe, day, slot)} className="tile meal-tile">
      <span className="tile__corner">{slot}</span>
      <FoodArt recipe={recipe} />
      <span className="tile__overlay"><span className="btn btn--block">Open recipe</span></span>
      <span className="tile__info">
        <span className="tile__name">{recipe.name}</span>
        <span>{recipe.minutes} min</span>
      </span>
    </Link>
  )
}

/** Compact row for looking ahead in the week */
export function MealRow({ recipe, day, slot }: { recipe: Recipe; day: number; slot: Slot }) {
  return (
    <Link to={recipeHref(recipe, day, slot)} className="meal-row">
      <FoodArt recipe={recipe} className="food-art--small" />
      <span className="meal-row__body">
        <span className="meal-row__name">{recipe.name}</span>
        <span className="chips">
          <span className="chip">{slot}</span>
          <span className="chip"><Icon name="clock" size={12} />{recipe.minutes} min</span>
          <CoverageChip recipe={recipe} />
        </span>
      </span>
    </Link>
  )
}
