import { Link } from 'react-router-dom'
import type { Recipe, Slot } from '../data/types'
import { coverage, coverageLabel } from '../lib/coverage'
import { Icon } from './Icon'

export function FoodArt({ recipe, className = '' }: { recipe: Recipe; className?: string }) {
  // Placeholder until real food photos exist
  return (
    <div className={`food-art ${className}`} style={{ background: recipe.tint }}>
      <Icon name="plate" size={40} />
    </div>
  )
}

export function CoverageChip({ recipe }: { recipe: Recipe }) {
  const c = coverage(recipe)
  return (
    <span className={`chip ${c.missing.length ? 'chip--missing' : 'chip--ok'}`}>
      <Icon name={c.missing.length ? 'tag' : 'check'} size={14} />
      {coverageLabel(c)}
    </span>
  )
}

const href = (recipe: Recipe, day: number, slot: Slot) => `/recipe/${recipe.id}?day=${day}&slot=${slot}`

/** Large card for today's meals */
export function MealCard({ recipe, day, slot }: { recipe: Recipe; day: number; slot: Slot }) {
  return (
    <Link to={href(recipe, day, slot)} className="meal-card">
      <div className="meal-card__art">
        <FoodArt recipe={recipe} />
        <span className="chip chip--glass">{slot}</span>
      </div>
      <div className="meal-card__body">
        <h3>{recipe.name}</h3>
        <div className="chips">
          <span className="chip"><Icon name="clock" size={14} />{recipe.minutes} min</span>
          <CoverageChip recipe={recipe} />
        </div>
      </div>
    </Link>
  )
}

/** Compact row for looking ahead in the week */
export function MealRow({ recipe, day, slot }: { recipe: Recipe; day: number; slot: Slot }) {
  return (
    <Link to={href(recipe, day, slot)} className="meal-row">
      <FoodArt recipe={recipe} className="food-art--small" />
      <div className="meal-row__body">
        <h3>{recipe.name}</h3>
        <div className="chips">
          <span className="chip">{slot}</span>
          <span className="chip"><Icon name="clock" size={14} />{recipe.minutes} min</span>
          <CoverageChip recipe={recipe} />
        </div>
      </div>
    </Link>
  )
}
