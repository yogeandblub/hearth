import { useState } from 'react'
import { Link } from 'react-router-dom'
import { pantry, profile, recipeById, recipes, week } from '../data/mock'
import { Icon } from '../components/Icon'
import { MealCard, MealRow } from '../components/MealCard'
import { dateFor, longDate, shortDay, todayIndex } from '../lib/dates'
import { useStore } from '../state/store'

export function Home() {
  const today = todayIndex()
  const [selected, setSelected] = useState(Math.min(today + 1, 6))
  const { approvals, resolveApproval, weeks } = useStore()
  const plan = weeks.this
  const [done, setDone] = useState<string | null>(null)

  const resolve = (id: string, accepted: boolean) => {
    resolveApproval(id, accepted)
    setDone(accepted ? 'Done. The plan and list are updated.' : 'Okay, nothing changed.')
  }

  const dinnersPlanned = plan.filter((d) => d.some((m) => m.slot === 'Dinner')).length
  const useSoon = Object.entries(pantry)
    .filter(([, p]) => p.expiresInDays !== undefined && p.expiresInDays <= 3)
    .sort(([, a], [, b]) => a.expiresInDays! - b.expiresInDays!)

  return (
    <div className="home">
      <h1>{longDate(dateFor(today))}</h1>

      <div className="home__grid">
        <div className="home__main">
          <section aria-labelledby="today">
            <h2 id="today">Today</h2>
            <div className="today-cards">
              {plan[today].map((m) => (
                <MealCard key={m.slot} recipe={recipeById(m.recipeId)!} day={today} slot={m.slot} />
              ))}
            </div>
          </section>

          <section aria-labelledby="week">
            <div className="section-head">
              <h2 id="week">This week</h2>
              <Link to="/plan" className="text-link">Open plan</Link>
            </div>
            <div className="week-strip" role="tablist" aria-label="Days">
              {plan.map((meals, d) => {
                const dinner = meals.find((m) => m.slot === 'Dinner')
                const date = dateFor(d)
                return (
                  <button key={d} role="tab" aria-selected={selected === d}
                    className={`day ${selected === d ? 'day--on' : ''} ${d < today ? 'day--past' : ''}`}
                    onClick={() => setSelected(d)}>
                    <span className="day__top">
                      <span className="day__name">{d === today ? 'Today' : shortDay(date)}</span>
                      <span className="day__num">{date.getDate()}</span>
                    </span>
                    {dinner && <span className="day__dinner">{recipeById(dinner.recipeId)!.name}</span>}
                    {profile.busyDays.includes(d) && <span className="chip chip--busy"><Icon name="bolt" size={12} />Busy</span>}
                  </button>
                )
              })}
            </div>
            <div className="day-meals" role="tabpanel">
              {plan[selected].map((m) => (
                <MealRow key={m.slot} recipe={recipeById(m.recipeId)!} day={selected} slot={m.slot} />
              ))}
            </div>
          </section>
        </div>

        <aside className="home__side">
          {(approvals.length > 0 || done) && (
            <section aria-labelledby="ok">
              <h2 id="ok">Needs your OK</h2>
              {approvals.map((a) => (
                <div key={a.id} className="approval">
                  <p><Icon name="spark" size={16} /> {a.text}</p>
                  <div className="approval__actions">
                    <button className="btn btn--primary" onClick={() => resolve(a.id, true)}>{a.action}</button>
                    <button className="btn" onClick={() => resolve(a.id, false)}>Not now</button>
                  </div>
                </div>
              ))}
              {done && approvals.length === 0 && <p className="approval approval--done"><Icon name="check" size={16} /> {done}</p>}
            </section>
          )}

          <section aria-labelledby="glance">
            <h2 id="glance">At a glance</h2>
            <ul className="glance">
              <li><strong>{dinnersPlanned}</strong> dinners planned</li>
              <li><strong>${week.spent}</strong> of ${profile.budget} spent</li>
              <li><strong>${week.saved.toFixed(2)}</strong> saved with coupons</li>
              <li><strong>{useSoon.length}</strong> items to use soon</li>
            </ul>
          </section>

          <section aria-labelledby="soon">
            <h2 id="soon">Use soon</h2>
            <ul className="use-soon">
              {useSoon.map(([key, p]) => {
                const uses = recipes.find((r) => r.ingredients.some((i) => i.key === key))
                return (
                  <li key={key}>
                    <span className="use-soon__name">{p.name}</span>
                    <span className={`chip ${p.expiresInDays! <= 1 ? 'chip--missing' : ''}`}>
                      {p.expiresInDays === 0 ? 'Today' : p.expiresInDays === 1 ? '1 day' : `${p.expiresInDays} days`}
                    </span>
                    {uses && <Link className="use-soon__link" to={`/recipe/${uses.id}`}>{uses.name}</Link>}
                  </li>
                )
              })}
            </ul>
          </section>
        </aside>
      </div>
    </div>
  )
}
