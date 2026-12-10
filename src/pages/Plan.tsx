import { useState, type CSSProperties } from 'react'
import { Link, useSearchParams } from 'react-router-dom'
import { recipeById } from '../data/mock'
import type { Slot, Week } from '../data/types'
import { CalendarConnect } from '../components/CalendarConnect'
import { Icon } from '../components/Icon'
import { CoverageChip, FoodArt, recipeHref } from '../components/MealCard'
import { todayIndex } from '../lib/dates'
import { alternatives, dateOf, isEditable, money, SLOTS, weekGroceries } from '../lib/plan'
import { useHousehold, useStore } from '../state/store'

const monthDay = (d: Date) => d.toLocaleDateString(undefined, { month: 'long', day: 'numeric' })

export function Plan() {
  const s = useStore()
  const h = useHousehold()
  const [params, setParams] = useSearchParams()
  const week: Week = params.get('week') === 'next' ? 'next' : 'this'
  const [swapping, setSwapping] = useState<{ day: number; slot: Slot } | null>(null)

  const days = s.weeks[week]
  const today = todayIndex()
  const g = weekGroceries(days, week === 'this' ? today : 0)
  const dinners = days.filter((d) => d.some((m) => m.slot === 'Dinner')).length
  const slots = SLOTS.filter((sl) => h.profile.meals.includes(sl) || days.some((d) => d.some((m) => m.slot === sl)))
  const setWeek = (w: Week) => { setSwapping(null); setParams(w === 'next' ? { week: 'next' } : {}) }

  return (
    <div className="plan">
      <div className="title-row">
        <h1 className="page-title">Week of {monthDay(dateOf(week, 0))}</h1>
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
            <p>I drafted next week from your answers, your busy nights, what you have and this week's deals. Swap anything you like, then approve it.</p>
            <div className="btn-row">
              <button className="btn btn--primary" onClick={s.approveNext}><Icon name="check" size={14} />Approve week</button>
              <button className="btn" onClick={() => s.openChat('For next week, ')}><Icon name="chat" size={14} />Ask for changes</button>
            </div>
          </div>
        )
      )}

      <CalendarConnect value={s.calendar} onChange={s.syncCalendar} week={week} />

      <ul className="stats stats--4">
        <li><strong>{dinners}</strong>dinners planned</li>
        <li><strong>{g.items.length}</strong>items to buy</li>
        <li><strong>{money(g.cost)}</strong>estimated groceries</li>
        <li><strong>{money(g.saved)}</strong>saved with deals</li>
      </ul>

      <div className="week-table" style={{ '--slots': slots.length } as CSSProperties}>
        <div className="week-table__head" aria-hidden="true">
          <span>Day</span>
          {slots.map((sl) => <span key={sl}>{sl}</span>)}
        </div>
        {days.map((meals, d) => {
          const date = dateOf(week, d)
          const editable = isEditable(week, d)
          const isToday = week === 'this' && d === today
          return (
            <section key={d} className={`plan-day ${editable ? '' : 'plan-day--past'} ${isToday ? 'plan-day--today' : ''}`} aria-label={date.toDateString()}>
              <div className="plan-day__label">
                <h2>{isToday ? 'Today' : date.toLocaleDateString(undefined, { weekday: 'long' })}</h2>
                <span>{monthDay(date)}</span>
                {h.busy[week].includes(d) && <span className="chip chip--busy"><Icon name="bolt" size={12} />Busy night</span>}
              </div>

              {slots.map((slot) => {
                const m = meals.find((x) => x.slot === slot)
                const r = m && recipeById(m.recipeId)
                const open = swapping?.day === d && swapping.slot === slot
                return (
                  <div key={slot} className={`plan-meal ${open ? 'plan-meal--open' : ''} ${r ? '' : 'plan-meal--empty'}`}>
                    <span className="plan-meal__slot">{slot}</span>
                    {r ? (
                      <>
                        <Link to={recipeHref(r, d, slot, week)} className="plan-meal__main">
                          <FoodArt recipe={r} className="food-art--small" />
                          <span className="plan-meal__name">{r.name}</span>
                        </Link>
                        <div className="chips">
                          <span className="chip"><Icon name="clock" size={12} />{r.minutes} min</span>
                          <CoverageChip recipe={r} />
                        </div>
                      </>
                    ) : <span className="plan-meal__none">Nothing planned</span>}
                    {editable && (
                      <button className="btn btn--small plan-meal__swap" aria-expanded={open}
                        onClick={() => setSwapping(open ? null : { day: d, slot })}>
                        <Icon name={r ? 'swap' : 'plus'} size={12} />{open ? 'Close' : r ? 'Swap' : 'Add'}
                      </button>
                    )}
                    {open && (
                      <div className="swap">
                        {alternatives(week, d, slot, meals, h).map((a) => (
                          <div key={a.recipe.id} className="swap__option">
                            <FoodArt recipe={a.recipe} className="food-art--tiny" />
                            <span className="swap__text">
                              <strong>{a.recipe.name}</strong>
                              {a.reasons[0] && <span>{a.reasons[0].text}</span>}
                            </span>
                            <button className="btn btn--small btn--primary"
                              onClick={() => { s.setMeal(week, d, slot, a.recipe.id); setSwapping(null) }}>
                              Choose
                            </button>
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                )
              })}
            </section>
          )
        })}
      </div>
    </div>
  )
}
