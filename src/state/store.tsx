// App state shared by every tab and the chat, saved in the browser so changes survive a refresh.
import { createContext, useContext, useEffect, useState, type ReactNode } from 'react'
import { approvals as seedApprovals, nextPlan, plan as thisPlan } from '../data/mock'
import type { Approval, PlannedMeal, Slot, Week } from '../data/types'
import { todayIndex } from '../lib/dates'

export type Card =
  | { type: 'recipe'; recipeId: string; week: Week; day: number; slot?: Slot; note?: string }
  | { type: 'swap'; recipeId: string; week: Week; day: number; slot: Slot; note?: string; done?: boolean }
  | { type: 'approve-week'; done?: boolean }
  | { type: 'list-add'; items: string[]; done?: boolean }

export interface Message {
  id: string
  from: 'agent' | 'you'
  text: string
  cards?: Card[]
}

interface Data {
  weeks: Record<Week, PlannedMeal[][]>
  nextApproved: boolean
  approvals: Approval[]
  list: string[]
  messages: Message[]
}

const KEY = 'agent-grandma:v1'
const seed = (): Data => ({
  weeks: { this: thisPlan, next: nextPlan },
  nextApproved: false,
  approvals: seedApprovals,
  list: [],
  messages: [{ id: 'hello', from: 'agent', text: 'Hi, I\'m keeping an eye on your kitchen. Ask me to swap a meal, find something quick, use up what\'s expiring, or approve next week.' }],
})

function load(): Data {
  try {
    const raw = localStorage.getItem(KEY)
    return raw ? { ...seed(), ...JSON.parse(raw) } : seed()
  } catch {
    return seed()
  }
}

interface Store extends Data {
  setMeal: (week: Week, day: number, slot: Slot, recipeId: string) => void
  approveNext: () => void
  resolveApproval: (id: string, accepted: boolean) => void
  addToList: (items: string[]) => void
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

  const setMeal: Store['setMeal'] = (week, day, slot, recipeId) =>
    setData((d) => {
      const days = d.weeks[week].map((meals, i) => {
        if (i !== day) return meals
        const rest = meals.filter((m) => m.slot !== slot)
        const order: Slot[] = ['Breakfast', 'Lunch', 'Dinner']
        return [...rest, { slot, recipeId }].sort((a, b) => order.indexOf(a.slot) - order.indexOf(b.slot))
      })
      return { ...d, weeks: { ...d.weeks, [week]: days } }
    })

  const store: Store = {
    ...data,
    setMeal,
    approveNext: () => setData((d) => ({ ...d, nextApproved: true })),
    resolveApproval: (id, accepted) => {
      const a = data.approvals.find((x) => x.id === id)
      if (accepted && a?.effect) {
        const day = Math.min(todayIndex() + a.effect.dayOffset, 6)
        setMeal('this', day, a.effect.slot, a.effect.recipeId)
      }
      setData((d) => ({ ...d, approvals: d.approvals.filter((x) => x.id !== id) }))
    },
    addToList: (items) => setData((d) => ({ ...d, list: [...new Set([...d.list, ...items])] })),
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
