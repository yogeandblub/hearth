// App state shared by every tab and the chat, saved in the browser so changes survive a refresh.
// Plans start from the household's onboarding answers and are redrafted when the calendar changes.
import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react'
import { nextPlan, plan as samplePlan } from '../data/mock'
import type { Approval, CalendarSync, Household, PlannedMeal, Profile, Slot, Week } from '../data/types'
import { todayIndex } from '../lib/dates'
import { nudges } from '../lib/nudges'
import { draftWeek } from '../lib/plan'

export type Card =
  | { type: 'recipe'; recipeId: string; week: Week; day: number; slot?: Slot; note?: string }
  | { type: 'swap'; recipeId: string; week: Week; day: number; slot: Slot; note?: string; done?: boolean }
  | { type: 'approve-week'; done?: boolean }
  | { type: 'list-add'; items: string[]; done?: boolean }
  | { type: 'learned'; facts: string[] }

export interface Message {
  id: string
  from: 'agent' | 'you'
  text: string
  cards?: Card[]
}

interface Data {
  profile: Profile | null // null until onboarding is done
  calendar: CalendarSync | null
  weeks: Record<Week, PlannedMeal[][]>
  nextApproved: boolean
  approvals: Approval[]
  dismissed: string[] // approval ids the household said no to
  list: string[] // items added by hand or from a recipe
  checked: string[] // list items already in the basket
  clipped: string[] // deal keys
  messages: Message[]
}

const KEY = 'agent-grandma:v3'
const seed = (): Data => ({
  profile: null,
  calendar: null,
  weeks: { this: samplePlan, next: nextPlan },
  nextApproved: false,
  approvals: [],
  dismissed: [],
  list: [],
  checked: [],
  clipped: [],
  messages: [], // the agent's first message comes at the end of onboarding
})

function load(): Data {
  try {
    const raw = localStorage.getItem(KEY)
    if (!raw) return seed()
    const d: Data = { ...seed(), ...JSON.parse(raw) }
    // Suggestions depend on today's date, so recompute them on every visit
    if (d.profile) d.approvals = nudges(d.weeks, householdOf(d.profile, d.calendar), d.clipped).filter((a) => !d.dismissed.includes(a.id))
    return d
  } catch {
    return seed()
  }
}

/** Nights the household called busy, plus nights the calendar says are busy */
export function householdOf(profile: Profile, calendar: CalendarSync | null): Household {
  const merge = (w: Week) => [...new Set([...profile.busyDays, ...(calendar?.busy[w] ?? [])])].sort()
  return { profile, busy: { this: merge('this'), next: merge('next') } }
}

/** Fresh plans for the rest of this week and all of next, from what the household told us */
function replan(d: Data, profile: Profile, calendar: CalendarSync | null): Data {
  const h = householdOf(profile, calendar)
  const weeks = { this: draftWeek('this', h, todayIndex(), d.weeks.this), next: draftWeek('next', h) }
  return { ...d, profile, calendar, weeks, nextApproved: false, dismissed: [], approvals: nudges(weeks, h, d.clipped) }
}

interface Store extends Data {
  household: Household | null
  finishOnboarding: (p: Profile, calendar: CalendarSync | null) => void
  updateProfile: (patch: Partial<Profile>) => void
  syncCalendar: (c: CalendarSync | null) => void
  setMeal: (week: Week, day: number, slot: Slot, recipeId: string) => void
  approveNext: () => void
  resolveApproval: (id: string, accepted: boolean) => void
  addToList: (items: string[]) => void
  removeFromList: (item: string) => void
  toggleChecked: (item: string) => void
  clip: (key: string) => void
  pushMessage: (m: Message) => void
  markCardDone: (messageId: string, index: number) => void
  chatOpen: boolean
  chatDraft: string
  openChat: (draft?: string) => void
  closeChat: () => void
  reset: () => void
}

const Ctx = createContext<Store | null>(null)

export function StoreProvider({ children }: { children: ReactNode }) {
  const [data, setData] = useState<Data>(load)
  const [chatOpen, setChatOpen] = useState(false)
  const [chatDraft, setChatDraft] = useState('')

  useEffect(() => { localStorage.setItem(KEY, JSON.stringify(data)) }, [data])

  const household = useMemo(() => (data.profile ? householdOf(data.profile, data.calendar) : null), [data.profile, data.calendar])

  const placeMeal = (d: Data, week: Week, day: number, slot: Slot, recipeId: string): Data => {
    const days = d.weeks[week].map((meals, i) => {
      if (i !== day) return meals
      const rest = meals.filter((m) => m.slot !== slot)
      const order: Slot[] = ['Breakfast', 'Lunch', 'Dinner']
      return [...rest, { slot, recipeId }].sort((a, b) => order.indexOf(a.slot) - order.indexOf(b.slot))
    })
    return { ...d, weeks: { ...d.weeks, [week]: days } }
  }

  // Recompute the agent's suggestions whenever the plan or calendar changes, keeping out ones already declined
  const withNudges = (d: Data): Data => {
    if (!d.profile) return d
    const h = householdOf(d.profile, d.calendar)
    return { ...d, approvals: nudges(d.weeks, h, d.clipped).filter((a) => !d.dismissed.includes(a.id)) }
  }

  const store: Store = {
    ...data,
    household,
    finishOnboarding: (p, calendar) => setData((d) => replan(d, p, calendar)),
    updateProfile: (patch) => setData((d) => {
      if (!d.profile) return d
      const profile = { ...d.profile, ...patch }
      // Learning about the household redrafts next week (unless already approved); this week gets suggestions
      if (d.nextApproved) return withNudges({ ...d, profile })
      const h = householdOf(profile, d.calendar)
      return withNudges({ ...d, profile, weeks: { ...d.weeks, next: draftWeek('next', h) } })
    }),
    syncCalendar: (calendar) => setData((d) => {
      if (!d.profile) return { ...d, calendar }
      // An approved week stays as it is; busy-night changes there become suggestions instead
      if (d.nextApproved) return withNudges({ ...d, calendar })
      const h = householdOf(d.profile, calendar)
      return withNudges({ ...d, calendar, weeks: { ...d.weeks, next: draftWeek('next', h) } })
    }),
    setMeal: (week, day, slot, recipeId) => setData((d) => withNudges(placeMeal(d, week, day, slot, recipeId))),
    approveNext: () => setData((d) => ({ ...d, nextApproved: true })),
    resolveApproval: (id, accepted) => setData((d) => {
      const a = d.approvals.find((x) => x.id === id)
      let next = { ...d, dismissed: accepted ? d.dismissed : [...d.dismissed, id] }
      if (accepted && a?.effect) next = placeMeal(next, a.effect.week, a.effect.day, a.effect.slot, a.effect.recipeId)
      if (accepted && a?.clip) next = { ...next, clipped: [...next.clipped, a.clip] }
      return withNudges({ ...next, approvals: next.approvals.filter((x) => x.id !== id) })
    }),
    addToList: (items) => setData((d) => ({ ...d, list: [...new Set([...d.list, ...items])] })),
    removeFromList: (item) => setData((d) => ({ ...d, list: d.list.filter((x) => x !== item), checked: d.checked.filter((x) => x !== item) })),
    toggleChecked: (item) => setData((d) => ({ ...d, checked: d.checked.includes(item) ? d.checked.filter((x) => x !== item) : [...d.checked, item] })),
    clip: (key) => setData((d) => withNudges({ ...d, clipped: [...new Set([...d.clipped, key])] })),
    pushMessage: (m) => setData((d) => ({ ...d, messages: [...d.messages, m] })),
    markCardDone: (messageId, index) =>
      setData((d) => ({
        ...d,
        messages: d.messages.map((m) =>
          m.id !== messageId ? m : { ...m, cards: m.cards?.map((c, i) => (i === index ? { ...c, done: true } : c)) },
        ),
      })),
    chatOpen,
    chatDraft,
    openChat: (draft = '') => { setChatDraft(draft); setChatOpen(true) },
    closeChat: () => setChatOpen(false),
    reset: () => setData(seed()),
  }

  return <Ctx.Provider value={store}>{children}</Ctx.Provider>
}

export function useStore() {
  const s = useContext(Ctx)
  if (!s) throw new Error('useStore must be used inside StoreProvider')
  return s
}

/** For pages behind onboarding, where the household always exists */
export function useHousehold(): Household {
  const h = useStore().household
  if (!h) throw new Error('Household is missing: this page should only render after onboarding')
  return h
}
