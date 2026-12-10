import { useEffect, useState } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { CalendarConnect } from '../components/CalendarConnect'
import { Icon } from '../components/Icon'
import { deals, pantry, prices, recipes } from '../data/mock'
import { useHousehold, useStore } from '../state/store'

type Filter = 'all' | 'soon'
const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
const label = (k: string) => (k.charAt(0).toUpperCase() + k.slice(1)).replace(/-/g, ' ')
const expiry = (d: number) => (d === 0 ? 'Use today' : d === 1 ? '1 day left' : `${d} days left`)

export function Kitchen() {
  const s = useStore()
  const h = useHousehold()
  const { hash } = useLocation()
  const [filter, setFilter] = useState<Filter>('all')
  // getElementById, not querySelector: an arbitrary hash (e.g. "#a=b&c") is not a valid selector and would throw
  useEffect(() => { if (hash) document.getElementById(decodeURIComponent(hash.slice(1)))?.scrollIntoView() }, [hash])

  const items = Object.entries(pantry)
    .filter(([, p]) => filter === 'all' || (p.expiresInDays ?? 99) <= 3)
    .sort(([, a], [, b]) => (a.expiresInDays ?? 99) - (b.expiresInDays ?? 99))
  const p = h.profile

  return (
    <div className="kitchen">
      <div className="title-row">
        <h1 className="page-title">Kitchen</h1>
        <div className="segmented" role="tablist" aria-label="Show">
          <button role="tab" aria-selected={filter === 'all'} onClick={() => setFilter('all')}>Everything</button>
          <button role="tab" aria-selected={filter === 'soon'} onClick={() => setFilter('soon')}>Use soon</button>
        </div>
      </div>

      <section aria-label="Pantry">
        <div className="tiles tiles--6">
          {items.map(([key, item]) => {
            const uses = recipes.filter((r) => r.ingredients.some((i) => i.key === key)).length
            const soon = (item.expiresInDays ?? 99) <= 3
            return (
              <div key={key} className={`tile pantry-tile ${soon ? 'pantry-tile--soon' : ''}`}>
                <span className="pantry-tile__name">{item.name}</span>
                {item.expiresInDays !== undefined && (
                  <span className={`chip ${item.expiresInDays <= 1 ? 'chip--missing' : ''}`}>{expiry(item.expiresInDays)}</span>
                )}
                <span className="tile__overlay">
                  <button className="btn btn--block" onClick={() => s.openChat(`Use up the ${item.name.toLowerCase()}`)}>Cook with it</button>
                </span>
                <span className="tile__info"><span>{uses ? `In ${uses} recipe${uses > 1 ? 's' : ''}` : 'Staple'}</span></span>
              </div>
            )
          })}
        </div>
      </section>

      <section aria-labelledby="deals">
        <h2 id="deals" className="bar">Deals this week</h2>
        <div className="tiles tiles--4">
          {deals.map((d) => {
            const on = s.clipped.includes(d.key)
            return (
              <div key={d.key} className="tile deal-tile">
                <span className="deal-tile__save">{d.save}</span>
                <span className="pantry-tile__name">{label(d.key)}</span>
                <span>{d.store}{prices[d.key] ? `, usually $${prices[d.key]}` : ''}</span>
                <button className={`btn btn--block ${on ? '' : 'btn--primary'}`} disabled={on} onClick={() => s.clip(d.key)}>
                  <Icon name={on ? 'check' : 'tag'} size={14} />{on ? 'Clipped' : 'Clip coupon'}
                </button>
              </div>
            )
          })}
        </div>
      </section>

      <section aria-labelledby="household-title" id="household">
        <div className="bar">
          <h2 id="household-title">Household</h2>
          <Link to="/welcome" className="bar__link">Change answers</Link>
        </div>
        <ul className="stats stats--3">
          <li><strong>{p.people}</strong>{p.people === 1 ? 'person' : 'people'}</li>
          <li><strong>{p.meals.length}</strong>{p.meals.join(', ').toLowerCase()}</li>
          <li><strong>${p.budget}</strong>a week</li>
          <li><strong>{p.busyMinutes} min</strong>on busy nights</li>
          <li><strong>{h.busy.this.length}</strong>busy nights: {h.busy.this.map((d) => DAYS[d]).join(', ') || 'none'}</li>
          <li><strong>{Object.keys(p.ratings).length}</strong>dishes you love</li>
        </ul>
        <div className="facts">
          <p><strong>Loves</strong> {p.likes.map(label).join(', ') || 'Anything'}</p>
          <p><strong>Keeps off the table</strong> {p.avoid.map(label).join(', ') || 'Nothing'}</p>
        </div>
        <CalendarConnect value={s.calendar} onChange={s.syncCalendar} />
        <div className="facts">
          <button className="btn" onClick={() => { if (confirm('Start over? This clears your plan, list and answers.')) s.reset() }}>Start over</button>
        </div>
      </section>
    </div>
  )
}
