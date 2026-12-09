import { useState } from 'react'
import { Link, useSearchParams } from 'react-router-dom'
import { profile, recipeById } from '../data/mock'
import type { Slot, Week } from '../data/types'
import { Icon } from '../components/Icon'
import { CoverageChip, FoodArt } from '../components/MealCard'
import { todayIndex } from '../lib/dates'
import { alternatives, dateOf, isEditable, money, weekGroceries } from '../lib/plan'
import { useStore } from '../state/store'

const monthDay = (d: Date) => d.toLocaleDateString(undefined, { month: 'long', day: 'numeric' })

export function Plan() {
  const s = useStore()
  const [params, setParams] = useSearchParams()
  const week: Week = params.get('week') === 'next' ? 'next' : 'this'
  const [swapping, setSwapping] = useState<{ day: number; slot: Slot } | null>(null)

  const days = s.weeks[week]
  const today = todayIndex()
  const g = weekGroceries(days, week === 'this' ? today : 0)
  const dinners = days.filter((d) => d.some((m) => m.slot === 'Dinner')).length
  const href = (id: string, d: number, slot: Slot) => `/recipe/${id}?day=${d}&slot=${slot}&week=${week}`
  const setWeek = (w: Week) => { setSwapping(null); setParams(w === 'next' ? { week: 'next' } : {}) }

  return (
    <div className="plan">
      <div className="plan__head">
        <h1>Week of {monthDay(dateOf(week, 0))}</h1>
        <div className="segmented" role="tablist" aria-label="Week">
          <button role="tab" aria-selected={week === 'this'} onClick={() => setWeek('this')}>This week</button>
          <button role="tab" aria-selected={week === 'next'} onClick={() => setWeek('next')}>
            Next week{!s.nextApproved && <span className="dot" aria-label="needs approval" />}
          </button>
        </div>
      </div>

      {week === 'next' && (
        s.nextApproved ? (
          <div className="banner banner--done"><Icon name="check" />Next week is approved. Your list and coupons are ready.</div>
        ) : (
          <div className="banner">
            <p><Icon name="spark" size={16} /> I drafted next week around your busy nights, what you have and this week's deals. Swap anything you like, then approve it.</p>
            <div className="approval__actions">
              <button className="btn btn--primary" onClick={s.approveNext}><Icon name="check" size={16} />Approve week</button>
              <button className="btn" onClick={() => s.openChat('For next week, ')}><Icon name="chat" size={16} />Ask for changes</button>
            </div>
          </div>
        )
      )}

      <ul className="glance glance--row">
        <li><strong>{dinners}</strong> dinners planned</li>
        <li><strong>{g.items.length}</strong> items to buy</li>
        <li><strong>{money(g.cost)}</strong> estimated groceries</li>
        <li><strong>{money(g.saved)}</strong> saved with deals</li>
      </ul>

      <ol className="days">
        {days.map((meals, d) => {
          const date = dateOf(week, d)
          const editable = isEditable(week, d)
          const isToday = week === 'this' && d === today
          return (
            <li key={d} className={`plan-day ${editable ? '' : 'plan-day--past'}`}>
              <div className="plan-day__label">
                <h2>{isToday ? 'Today' : date.toLocaleDateString(undefined, { weekday: 'long' })}</h2>
                <span className="plan-day__date">{monthDay(date)}</span>
                {profile.busyDays.includes(d) && <span className="chip chip--busy"><Icon name="bolt" size={12} />Busy</span>}
              </div>

              <div className="plan-day__meals">
                {meals.map((m) => {
                  const r = recipeById(m.recipeId)!
                  const open = swapping?.day === d && swapping.slot === m.slot
                  return (
                    <div key={m.slot} className={`plan-meal ${open ? 'plan-meal--open' : ''}`}>
                      <Link to={href(r.id, d, m.slot)} className="plan-meal__art" tabIndex={-1} aria-hidden="true">
                        <FoodArt recipe={r} className="food-art--small" />
                      </Link>
                      <div className="plan-meal__text">
                        <Link to={href(r.id, d, m.slot)} className="plan-meal__name"><h3>{r.name}</h3></Link>
                        <div className="chips">
                          <span className="chip">{m.slot}</span>
                          <span className="chip"><Icon name="clock" size={14} />{r.minutes} min</span>
                          <CoverageChip recipe={r} />
                          {editable && (
                            <button className="btn btn--small plan-meal__swap" aria-expanded={open}
                              onClick={() => setSwapping(open ? null : { day: d, slot: m.slot })}>
                              <Icon name="swap" size={14} />{open ? 'Keep' : 'Swap'}
                            </button>
                          )}
                        </div>
                      </div>
                      {open && (
                        <div className="swap">
                          {alternatives(d, m.slot, meals).map((a) => (
                            <div key={a.recipe.id} className="swap__option">
                              <FoodArt recipe={a.recipe} className="food-art--tiny" />
                              <span className="swap__text">
                                <strong>{a.recipe.name}</strong>
                                {a.reasons[0] && <span>{a.reasons[0].text}</span>}
                              </span>
                              <button className="btn btn--small btn--primary"
                                onClick={() => { s.setMeal(week, d, m.slot, a.recipe.id); setSwapping(null) }}>
                                Choose
                              </button>
                            </div>
                          ))}
                        </div>
                      )}
                    </div>
                  )
                })}
              </div>
            </li>
          )
        })}
      </ol>
    </div>
  )
}
