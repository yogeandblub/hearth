// The grocery list: what the planned meals still need, plus anything added by hand.
import type { PlannedMeal, Week } from '../data/types'
import { todayIndex } from './dates'
import { weekGroceries } from './plan'

export interface ListItem {
  name: string
  price?: number
  save: number
  deal?: string
  store?: string
  dealKey?: string
  for: string[] // meals that need it
}

export interface ListSection { id: 'this' | 'next' | 'you'; title: string; items: ListItem[] }

export function groceryList(weeks: Record<Week, PlannedMeal[][]>, nextApproved: boolean, manual: string[]) {
  const toItems = (g: ReturnType<typeof weekGroceries>): ListItem[] =>
    g.items.map((i) => ({ name: i.name, price: i.price, save: i.save, deal: i.deal, store: i.store, dealKey: i.save ? i.key : undefined, for: i.for }))

  const thisWeek = toItems(weekGroceries(weeks.this, todayIndex()))
  const nextWeek = nextApproved
    ? toItems(weekGroceries(weeks.next)).filter((i) => !thisWeek.some((t) => t.name === i.name))
    : []
  const planned = new Set([...thisWeek, ...nextWeek].map((i) => i.name.toLowerCase()))
  const yours: ListItem[] = manual.filter((n) => !planned.has(n.toLowerCase())).map((name) => ({ name, save: 0, for: [] }))

  const sections: ListSection[] = [
    { id: 'this' as const, title: 'For this week', items: thisWeek },
    { id: 'next' as const, title: 'For next week', items: nextWeek },
    { id: 'you' as const, title: 'Added by you', items: yours },
  ].filter((s) => s.items.length || s.id === 'you')

  const all = sections.flatMap((s) => s.items)
  return {
    sections,
    all,
    cost: all.reduce((s, i) => s + (i.price ?? 0) - i.save, 0),
    saved: all.reduce((s, i) => s + i.save, 0),
  }
}
