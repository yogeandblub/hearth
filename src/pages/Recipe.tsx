import { Link, useNavigate, useParams, useSearchParams } from 'react-router-dom'
import { recipeById } from '../data/mock'
import type { Week } from '../data/types'
import { Icon, type IconName } from '../components/Icon'
import { CoverageChip, FoodArt } from '../components/MealCard'
import { coverage } from '../lib/coverage'
import { dayName, todayIndex } from '../lib/dates'
import { groceryList } from '../lib/list'
import { dateOf } from '../lib/plan'
import { useHousehold, useStore } from '../state/store'
import { whyPicked, type ReasonKind } from '../lib/why'

const reasonIcon: Record<ReasonKind, IconName> = {
  expiring: 'leaf', busy: 'bolt', taste: 'heart', similar: 'heart', deal: 'tag', pantry: 'check',
}

export function RecipePage() {
  const { id = '' } = useParams()
  const [params] = useSearchParams()
  const s = useStore()
  const h = useHousehold()
  const navigate = useNavigate()
  const recipe = recipeById(id)

  if (!recipe) {
    return (
      <div className="recipe">
        <Link to="/" className="back"><Icon name="back" />Home</Link>
        <h1 className="page-title">Recipe not found</h1>
      </div>
    )
  }

  // Which day this meal is planned for: from the link, else the first planned day this week, else today
  const week: Week = params.get('week') === 'next' ? 'next' : 'this'
  const planned = s.weeks[week].findIndex((d) => d.some((m) => m.recipeId === recipe.id))
  const day = params.has('day') ? Number(params.get('day')) : planned >= 0 ? planned : todayIndex()
  const slot = params.get('slot') ?? s.weeks[week][day]?.find((m) => m.recipeId === recipe.id)?.slot
  const cov = coverage(recipe)
  const reasons = whyPicked(recipe, week, day, h)
  const when = week === 'this' && day === todayIndex() ? 'Today' : `${week === 'next' ? 'Next ' : ''}${dayName(dateOf(week, day))}`
  const onList = groceryList(s.weeks, s.nextApproved, s.list).all.map((i) => i.name)
  const added = cov.missing.every((m) => onList.includes(m.name))

  return (
    <article className="recipe">
      <button className="back" onClick={() => (window.history.state?.idx > 0 ? navigate(-1) : navigate('/'))}>
        <Icon name="back" size={16} />Back
      </button>

      <div className="recipe__top">
        <div className="recipe__hero tile">
          <FoodArt recipe={recipe} className="food-art--hero" />
        </div>
        <header className="recipe__head">
          <h1 className="page-title">{recipe.name}</h1>
          <div className="chips">
            {slot && <span className="chip">{when} {slot.toLowerCase()}</span>}
            <span className="chip"><Icon name="clock" size={12} />{recipe.minutes} min</span>
            <span className="chip"><Icon name="people" size={12} />Serves {recipe.servings}</span>
            <CoverageChip recipe={recipe} />
          </div>
          {reasons.length > 0 && (
            <section aria-labelledby="why" className="why">
              <h2 id="why" className="bar">Why your agent picked this</h2>
              <ul>
                {reasons.map((r) => (
                  <li key={r.kind + r.text} className="why__item">
                    <span className="why__icon"><Icon name={reasonIcon[r.kind]} size={16} /></span>
                    {r.text}
                  </li>
                ))}
              </ul>
            </section>
          )}
        </header>
      </div>

      <div className="split">
        <section aria-labelledby="steps" className="split__main">
          <h2 id="steps" className="bar">Steps</h2>
          <ol className="steps">
            {recipe.steps.map((step, n) => <li key={n}><span className="steps__n">{n + 1}</span>{step}</li>)}
          </ol>
        </section>

        <aside className="split__side" aria-labelledby="ingredients">
          <h2 id="ingredients" className="bar">Ingredients</h2>
          {cov.missing.length > 0 && (
            <div className="ing-group">
              <h3 className="ing-group__title">Missing ({cov.missing.length})</h3>
              <ul className="rows">
                {cov.missing.map((m) => (
                  <li key={m.key} className="row row--missing">
                    <span className="row__name">{m.name}</span>
                    <span>{m.qty}</span>
                    {m.deal && <span className="chip chip--deal"><Icon name="tag" size={12} />{m.deal.save} at {m.deal.store}</span>}
                  </li>
                ))}
              </ul>
              <button className={`btn btn--block ${added ? '' : 'btn--primary'}`} onClick={() => s.addToList(cov.missing.map((m) => m.name))} disabled={added}>
                <Icon name={added ? 'check' : 'plus'} size={14} />
                {added ? 'On your list' : 'Add missing to list'}
              </button>
            </div>
          )}
          <div className="ing-group">
            <h3 className="ing-group__title">At home ({cov.have.length})</h3>
            <ul className="rows">
              {cov.have.map((i) => (
                <li key={i.key} className="row">
                  <span className="row__name"><Icon name="check" size={14} />{i.name}</span>
                  <span>{i.qty}</span>
                </li>
              ))}
            </ul>
          </div>
        </aside>
      </div>
    </article>
  )
}
