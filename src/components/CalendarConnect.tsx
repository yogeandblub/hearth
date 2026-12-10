import { useState } from 'react'
import type { CalendarSync, Week } from '../data/types'
import { busyNights, CLIENT_ID, fetchBusy, sampleBusy } from '../lib/gcal'
import { Icon } from './Icon'

const SHORT = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
const nights = (days: number[]) => (days.length ? days.map((d) => SHORT[d]).join(', ') : 'none')

/**
 * Connect, re-sync or disconnect Google Calendar. Without a Google client ID configured,
 * offers a sample calendar so the flow can still be tried.
 */
export function CalendarConnect({ value, onChange, week = 'this' }: {
  value: CalendarSync | null
  onChange: (c: CalendarSync | null) => void
  week?: Week
}) {
  const [state, setState] = useState<'idle' | 'busy' | { error: string }>('idle')

  const run = async (source: CalendarSync['source']) => {
    setState('busy')
    try {
      const blocks = source === 'google' ? await fetchBusy() : sampleBusy()
      onChange({ source, busy: busyNights(blocks), syncedAt: new Date().toISOString() })
      setState('idle')
    } catch (e) {
      setState({ error: e instanceof Error ? e.message : 'Something went wrong.' })
    }
  }

  const error = typeof state === 'object' ? state.error : null
  const time = value && new Date(value.syncedAt).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' })

  return (
    <div className="cal">
      <span className="cal__icon"><Icon name="plan" size={22} /></span>
      {value ? (
        <p className="cal__text">
          {value.source === 'google' ? 'Google Calendar' : 'Sample calendar'} synced at {time}.
          Busy nights {week === 'next' ? 'next week' : 'this week'}: <strong>{nights(value.busy[week])}</strong>.
        </p>
      ) : (
        <p className="cal__text">
          {CLIENT_ID
            ? 'Connect Google Calendar and I\'ll plan quick dinners on nights you have plans. I only see when you\'re busy, never what the event is.'
            : 'Google Calendar connects once this site has a Google client ID. Try it with a sample calendar for now.'}
        </p>
      )}
      <div className="cal__actions">
        {value ? (
          <>
            <button className="btn" disabled={state === 'busy'} onClick={() => run(value.source)}>
              <Icon name="swap" size={14} />{state === 'busy' ? 'Syncing' : 'Sync'}
            </button>
            <button className="btn" onClick={() => onChange(null)}>Disconnect</button>
          </>
        ) : CLIENT_ID ? (
          <button className="btn btn--primary" disabled={state === 'busy'} onClick={() => run('google')}>
            {state === 'busy' ? 'Connecting' : 'Connect Google Calendar'}
          </button>
        ) : (
          <button className="btn btn--primary" disabled={state === 'busy'} onClick={() => run('sample')}>Use a sample calendar</button>
        )}
      </div>
      {error && <p className="cal__error" role="alert">{error}</p>}
    </div>
  )
}
