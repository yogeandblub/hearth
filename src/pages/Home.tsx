import { useState } from 'react'
import { Link } from 'react-router-dom'
import { pantry, recipeById, recipes, week } from '../data/mock'
import { Icon } from '../components/Icon'
import { MealRow, MealTile } from '../components/MealCard'
import { dateFor, longDate, shortDay, todayIndex } from '../lib/dates'
import { useHousehold, useStore } from '../state/store'

export function Home() {
  const today = todayIndex()
  const [selected, setSelected] = useState(Math.min(today + 1, 6))
  const { approvals, resolveApproval, weeks } = useStore()
  const h = useHousehold()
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
      <h1 className="page-title">{longDate(dateFor(today))}</h1>

      <div className="split">
        <div className="split__main">
          <section aria-labelledby="today">
            <h2 id="today" className="bar">Today</h2>
            {plan[today].length ? (
              <div className="tiles tiles--3">
                {plan[today].map((m) => <MealTile key={m.slot} recipe={recipeById(m.recipeId)!} day={today} slot={m.slot} />)}
              </div>
            ) : <p className="empty">Nothing planned today. Ask me in chat for an idea.</p>}
          </section>

          <section aria-labelledby="week">
            <div className="bar">
              <h2 id="week">This week</h2>
              <Link to="/plan" className="bar__link">Open plan</Link>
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
                      <span>{d === today ? 'Today' : shortDay(date)}</span>
                      <span>{date.getDate()}</span>
                    </span>
                    {dinner && <span className="day__dinner">{recipeById(dinner.recipeId)!.name}</span>}
                    {h.busy.this.includes(d) && <span className="chip chip--busy"><Icon name="bolt" size={12} />Busy</span>}
                  </button>
                )
              })}
            </div>
            <div className="day-meals" role="tabpanel">
              {plan[selected].map((m) => <MealRow key={m.slot} recipe={recipeById(m.recipeId)!} day={selected} slot={m.slot} />)}
            </div>
          </section>
        </div>

        <aside className="split__side">
          {(approvals.length > 0 || done) && (
            <section aria-labelledby="ok">
              <h2 id="ok" className="bar">Needs your OK</h2>
              {approvals.map((a) => (
                <div key={a.id} className="approval">
                  <p>{a.text}</p>
                  <div className="btn-row">
                    <button className="btn btn--primary" onClick={() => resolve(a.id, true)}>{a.action}</button>
                    <button className="btn" onClick={() => resolve(a.id, false)}>Not now</button>
                  </div>
                </div>
              ))}
              {done && approvals.length === 0 && <p className="approval"><Icon name="check" size={16} /> {done}</p>}
            </section>
          )}

          <section aria-labelledby="glance">
            <h2 id="glance" className="bar">At a glance</h2>
            <ul className="stats stats--2">
              <li><strong>{dinnersPlanned}</strong>dinners planned</li>
              <li><strong>${week.spent}</strong>of ${h.profile.budget} spent</li>
              <li><strong>${week.saved.toFixed(2)}</strong>saved with coupons</li>
              <li><strong>{useSoon.length}</strong>items to use soon</li>
            </ul>
          </section>

          <section aria-labelledby="soon">
            <h2 id="soon" className="bar">Use soon</h2>
            <ul className="rows">
              {useSoon.map(([key, p]) => {
                const uses = recipes.find((r) => r.ingredients.some((i) => i.key === key))
                return (
                  <li key={key} className="row">
                    <span className="row__name">{p.name}</span>
                    <span className={`chip ${p.expiresInDays! <= 1 ? 'chip--missing' : ''}`}>
                      {p.expiresInDays === 0 ? 'Today' : p.expiresInDays === 1 ? '1 day' : `${p.expiresInDays} days`}
                    </span>
                    {uses && <Link className="row__link" to={`/recipe/${uses.id}`}>{uses.name}</Link>}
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
