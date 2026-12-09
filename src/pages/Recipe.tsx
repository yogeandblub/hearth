import { Link, useNavigate, useParams, useSearchParams } from 'react-router-dom'
import { recipeById } from '../data/mock'
import type { Week } from '../data/types'
import { Icon, type IconName } from '../components/Icon'
import { CoverageChip, FoodArt } from '../components/MealCard'
import { coverage } from '../lib/coverage'
import { dayName, todayIndex } from '../lib/dates'
import { dateOf } from '../lib/plan'
import { useStore } from '../state/store'
import { whyPicked, type ReasonKind } from '../lib/why'

const reasonIcon: Record<ReasonKind, IconName> = {
  expiring: 'leaf', busy: 'bolt', taste: 'heart', similar: 'heart', deal: 'tag', pantry: 'check',
}

export function RecipePage() {
  const { id = '' } = useParams()
  const [params] = useSearchParams()
  const { weeks, list, addToList } = useStore()
  const navigate = useNavigate()
  const recipe = recipeById(id)

  if (!recipe) {
    return (
      <div className="recipe">
        <Link to="/" className="back"><Icon name="back" />Home</Link>
        <h1>Recipe not found</h1>
      </div>
    )
  }

  // Which day this meal is planned for: from the link, else the first planned day this week, else today
  const week: Week = params.get('week') === 'next' ? 'next' : 'this'
  const planned = weeks[week].findIndex((d) => d.some((m) => m.recipeId === recipe.id))
  const day = params.has('day') ? Number(params.get('day')) : planned >= 0 ? planned : todayIndex()
  const slot = params.get('slot') ?? weeks[week][day]?.find((m) => m.recipeId === recipe.id)?.slot
  const cov = coverage(recipe)
  const reasons = whyPicked(recipe, day)
  const when = week === 'this' && day === todayIndex() ? 'Today' : `${week === 'next' ? 'Next ' : ''}${dayName(dateOf(week, day))}`
  const added = cov.missing.every((m) => list.includes(m.name))

  return (
    <article className="recipe">
      <button className="back" onClick={() => (window.history.state?.idx > 0 ? navigate(-1) : navigate('/'))}>
        <Icon name="back" />Back
      </button>

      <header className="recipe__head">
        <h1>{recipe.name}</h1>
        <div className="chips">
          {slot && <span className="chip">{when} {slot.toLowerCase()}</span>}
          <span className="chip"><Icon name="clock" size={14} />{recipe.minutes} min</span>
          <span className="chip"><Icon name="people" size={14} />Serves {recipe.servings}</span>
          <CoverageChip recipe={recipe} />
        </div>
      </header>

      <FoodArt recipe={recipe} className="food-art--hero" />

      <div className="recipe__grid">
        <div className="recipe__main">
          {reasons.length > 0 && (
            <section aria-labelledby="why" className="why">
              <h2 id="why">Why your agent picked this</h2>
              <ul>
                {reasons.map((r) => (
                  <li key={r.kind + r.text} className={`why__item why__item--${r.kind}`}>
                    <span className="why__icon"><Icon name={reasonIcon[r.kind]} size={16} /></span>
                    {r.text}
                  </li>
                ))}
              </ul>
            </section>
          )}

          <section aria-labelledby="steps">
            <h2 id="steps">Steps</h2>
            <ol className="steps">
              {recipe.steps.map((s, n) => <li key={n}>{s}</li>)}
            </ol>
          </section>
        </div>

        <aside className="recipe__side">
          <section aria-labelledby="ingredients" className="ingredients">
            <h2 id="ingredients">Ingredients</h2>

            {cov.missing.length > 0 && (
              <div className="ing-group ing-group--missing">
                <h3>Missing ({cov.missing.length})</h3>
                <ul>
                  {cov.missing.map((m) => (
                    <li key={m.key}>
                      <span className="ing__name">{m.name}</span>
                      <span className="ing__qty">{m.qty}</span>
                      {m.deal && <span className="chip chip--deal"><Icon name="tag" size={12} />{m.deal.save} at {m.deal.store}</span>}
                    </li>
                  ))}
                </ul>
                <button className={`btn ${added ? '' : 'btn--primary'} btn--block`} onClick={() => addToList(cov.missing.map((m) => m.name))} disabled={added}>
                  <Icon name={added ? 'check' : 'plus'} size={16} />
                  {added ? 'Added to your list' : 'Add missing to list'}
                </button>
              </div>
            )}

            <div className="ing-group">
              <h3>At home ({cov.have.length})</h3>
              <ul>
                {cov.have.map((h) => (
                  <li key={h.key}>
                    <span className="ing__name"><Icon name="check" size={14} />{h.name}</span>
                    <span className="ing__qty">{h.qty}</span>
                  </li>
                ))}
              </ul>
            </div>
          </section>
        </aside>
      </div>
    </article>
  )
}
