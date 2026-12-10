// Reads busy times from Google Calendar so the agent plans quick dinners on busy nights.
//
// Runs entirely in the browser with Google Identity Services: the user signs in with a
// Google popup and grants read access to free/busy times only (no event titles or details).
// The OAuth client ID is public by design, so it is safe in a static site. Set it in
// .env.local as VITE_GOOGLE_CLIENT_ID, and add the site's origins to that client in
// Google Cloud Console (http://localhost:5173 and https://agent-grandma.cdantonio-portfolio.workers.dev).
import type { Week } from '../data/types'
import { dateFor } from './dates'

export const CLIENT_ID = import.meta.env.VITE_GOOGLE_CLIENT_ID as string | undefined
const SCOPE = 'https://www.googleapis.com/auth/calendar.freebusy'

export interface Busy { start: Date; end: Date }

interface TokenResponse { access_token?: string; error?: string }
interface TokenClient { requestAccessToken: () => void }
declare global {
  interface Window {
    google?: { accounts: { oauth2: { initTokenClient: (c: { client_id: string; scope: string; callback: (r: TokenResponse) => void; error_callback?: (e: { type: string }) => void }) => TokenClient } } }
  }
}

function loadGis(): Promise<void> {
  if (window.google?.accounts) return Promise.resolve()
  return new Promise((resolve, reject) => {
    const s = document.createElement('script')
    s.src = 'https://accounts.google.com/gsi/client'
    s.async = true
    s.onload = () => resolve()
    s.onerror = () => reject(new Error('Could not reach Google. Check your connection and try again.'))
    document.head.appendChild(s)
  })
}

async function getToken(): Promise<string> {
  if (!CLIENT_ID) throw new Error('Google Calendar is not set up for this site yet.')
  await loadGis()
  return new Promise((resolve, reject) => {
    window.google!.accounts.oauth2.initTokenClient({
      client_id: CLIENT_ID,
      scope: SCOPE,
      callback: (r) => (r.access_token ? resolve(r.access_token) : reject(new Error(r.error ?? 'Google did not grant access.'))),
      error_callback: (e) => reject(new Error(e.type === 'popup_closed' ? 'The Google window was closed before connecting.' : 'Google sign-in failed.')),
    }).requestAccessToken()
  })
}

/** Busy blocks on the primary calendar for this week and next (Monday to Sunday) */
export async function fetchBusy(): Promise<Busy[]> {
  const token = await getToken()
  const start = dateFor(0); start.setHours(0, 0, 0, 0)
  const end = dateFor(14); end.setHours(0, 0, 0, 0)
  const res = await fetch('https://www.googleapis.com/calendar/v3/freeBusy', {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ timeMin: start.toISOString(), timeMax: end.toISOString(), items: [{ id: 'primary' }] }),
  })
  if (!res.ok) throw new Error(`Google Calendar answered ${res.status}. Try connecting again.`)
  const data = await res.json() as { calendars: Record<string, { busy: { start: string; end: string }[] }> }
  return (data.calendars.primary?.busy ?? []).map((b) => ({ start: new Date(b.start), end: new Date(b.end) }))
}

/** A made-up week of commitments, for trying the flow without a Google account */
export function sampleBusy(): Busy[] {
  const at = (day: number, from: number, to: number) => {
    const s = dateFor(day); s.setHours(from, 0, 0, 0)
    const e = dateFor(day); e.setHours(to, 0, 0, 0)
    return { start: s, end: e }
  }
  return [at(0, 9, 17), at(1, 17, 19), at(3, 18, 20), at(4, 12, 13), at(8, 17, 20), at(9, 9, 10), at(11, 19, 21), at(12, 16, 18)]
}

/**
 * Does this day's calendar leave too little time to cook a proper dinner?
 * Gets the busy blocks that touch the given day (any time, any length).
 *
 * Default rule: a commitment that overlaps 5 to 8 pm makes it a busy night.
 * Tune this to how the household actually lives: a late meeting that ends at 5:15
 * might not matter, while a full day of meetings might leave nobody wanting to cook.
 */
export function isBusyEvening(blocks: Busy[], day: Date): boolean {
  const from = new Date(day); from.setHours(17, 0, 0, 0)
  const to = new Date(day); to.setHours(20, 0, 0, 0)
  return blocks.some((b) => b.start < to && b.end > from)
}

/** Busy nights for this week and next, as day indexes (0 = Monday) */
export function busyNights(blocks: Busy[]): Record<Week, number[]> {
  const out: Record<Week, number[]> = { this: [], next: [] }
  for (let i = 0; i < 14; i++) {
    const day = dateFor(i)
    const onDay = blocks.filter((b) => b.start.toDateString() === day.toDateString() || b.end.toDateString() === day.toDateString())
    if (isBusyEvening(onDay, day)) out[i < 7 ? 'this' : 'next'].push(i % 7)
  }
  return out
}
