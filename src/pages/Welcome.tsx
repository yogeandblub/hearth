// Onboarding: the household's answers become the profile every plan is drafted from.
// Also reachable later from Kitchen > Household to change answers and replan.
import { useState, type ReactNode } from 'react'
import { useNavigate } from 'react-router-dom'
import { CalendarConnect } from '../components/CalendarConnect'
import { recipes, sampleProfile } from '../data/mock'
import type { CalendarSync, Profile, Slot } from '../data/types'
import { useStore } from '../state/store'

const DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']
const toggle = <T,>(xs: T[], x: T) => (xs.includes(x) ? xs.filter((y) => y !== x) : [...xs, x])

// Onboarding only asks who's eating, which meals and which nights are busy. Tastes, limits and budget
// are learned in chat, where the agent can ask follow-ups and the household can explain.
const blank: Profile = { people: 2, meals: ['Dinner'], likes: [], avoid: [], busyDays: [], busyMinutes: 30, ratings: {}, budget: 100, notes: [] }

const intro = (p: Profile) => p.likes.length
  ? 'Your week is planned. Ask me for a swap, something quick, or what to buy.'
  : 'Your first week is drafted from the basics. Now tell me about your cooking: what do you love to eat?'

function Choice({ on, onClick, children, wide }: { on: boolean; onClick: () => void; children: ReactNode; wide?: boolean }) {
  return (
    <button type="button" className={`choice ${on ? 'choice--on' : ''} ${wide ? 'choice--wide' : ''}`} aria-pressed={on} onClick={onClick}>
      {children}
    </button>
  )
}

export function Welcome() {
  const s = useStore()
  const navigate = useNavigate()
  const [p, setP] = useState<Profile>(s.profile ?? blank)
  const [calendar, setCalendar] = useState<CalendarSync | null>(s.calendar)
  const [step, setStep] = useState(0)
  const [planning, setPlanning] = useState(false)
  const set = (patch: Partial<Profile>) => setP((x) => ({ ...x, ...patch }))

  const steps: { q: string; ok: boolean; body: ReactNode }[] = [
    {
      q: 'Who are you cooking for?', ok: true,
      body: (
        <div className="choices choices--6">
          {[1, 2, 3, 4, 5, 6].map((n) => (
            <Choice key={n} on={p.people === n} onClick={() => set({ people: n })}>
              <span className="choice__big">{n}</span>{n === 1 ? 'Just me' : n === 6 ? '6 or more' : `${n} people`}
            </Choice>
          ))}
        </div>
      ),
    },
    {
      q: 'Which meals should I plan?', ok: p.meals.length > 0,
      body: (
        <div className="choices choices--3">
          {(['Breakfast', 'Lunch', 'Dinner'] as Slot[]).map((m) => (
            <Choice key={m} on={p.meals.includes(m)} onClick={() => set({ meals: toggle(p.meals, m) })}>
              <span className="choice__big">{m}</span>
            </Choice>
          ))}
        </div>
      ),
    },
    {
      q: 'Which nights are busy?', ok: true,
      body: (
        <>
          <CalendarConnect value={calendar} onChange={setCalendar} />
          <div className="choices choices--7">
            {DAYS.map((d, i) => (
              <Choice key={d} on={p.busyDays.includes(i) || !!calendar?.busy.this.includes(i)} onClick={() => set({ busyDays: toggle(p.busyDays, i) })}>
                <span className="choice__big">{d.slice(0, 3)}</span>
                {calendar?.busy.this.includes(i) ? 'From calendar' : 'Every week'}
              </Choice>
            ))}
          </div>
        </>
      ),
    },
  ]

  const finish = (profile: Profile, cal: CalendarSync | null) => {
    s.finishOnboarding(profile, cal)
    s.pushMessage({ id: crypto.randomUUID(), from: 'agent', text: intro(profile) })
    setPlanning(true)
    // Short "agent at work" moment, skipped when the user prefers less motion
    const wait = window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 1800
    setTimeout(() => { navigate('/plan'); s.openChat() }, wait)
  }

  if (planning) {
    const names = recipes.map((r) => r.name)
    return (
      <div className="planning" role="status">
        {[0, 1, 2].map((row) => (
          <div key={row} className={`marquee ${row % 2 ? 'marquee--reverse' : ''}`} aria-hidden="true">
            <div className="marquee__inner">{[...names, ...names].map((n, i) => <span key={i}>{n}</span>)}</div>
          </div>
        ))}
        <h1>Planning your week</h1>
      </div>
    )
  }

  const current = steps[step]
  const last = step === steps.length - 1
  return (
    <div className="welcome">
      <header className="topbar">
        <span className="brand">Agent Grandma</span>
        <ol className="progress" aria-label={`Question ${step + 1} of ${steps.length}`}>
          {steps.map((_, i) => <li key={i} className={i <= step ? 'progress--on' : ''} />)}
        </ol>
      </header>

      <main className="welcome__body">
        <h1 key={step} className="welcome__q">{current.q}</h1>
        {current.body}
      </main>

      <footer className="footbar welcome__foot">
        <button className="footbar__cell" disabled={step === 0} onClick={() => setStep(step - 1)}>Back</button>
        <button className="footbar__cell footbar__mid" onClick={() => finish(sampleProfile, null)}>Skip with a sample household</button>
        <button className="footbar__cell footbar__go" disabled={!current.ok}
          onClick={() => (last ? finish(p, calendar) : setStep(step + 1))}>
          {last ? 'Plan my week' : 'Next'}
        </button>
      </footer>
    </div>
  )
}
