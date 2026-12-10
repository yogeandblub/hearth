import { useEffect } from 'react'
import { Link, Navigate, NavLink, Outlet } from 'react-router-dom'
import { groceryList } from '../lib/list'
import { money } from '../lib/plan'
import { useStore } from '../state/store'
import { ChatPanel } from './ChatPanel'
import { Grandma } from './Grandma'
import { Icon, type IconName } from './Icon'

const tabs: { label: string; to: string; icon: IconName }[] = [
  { label: 'Home', to: '/', icon: 'home' },
  { label: 'Plan', to: '/plan', icon: 'plan' },
  { label: 'List', to: '/list', icon: 'list' },
  { label: 'Kitchen', to: '/kitchen', icon: 'kitchen' },
]

function Tabs({ className, left }: { className: string; left?: number }) {
  const { openChat, chatOpen } = useStore()
  return (
    <nav className={className} aria-label="Main">
      {tabs.map((t) => (
        <NavLink key={t.label} to={t.to} end={t.to === '/'} className="tab">
          <Icon name={t.icon} size={18} />
          <span>{t.label}</span>
          {t.to === '/list' && left ? <span className="tab__count">{left}</span> : null}
        </NavLink>
      ))}
      <button className={`tab ${chatOpen ? 'active' : ''}`} onClick={() => openChat()} aria-haspopup="dialog">
        <Icon name="chat" size={18} />
        <span>Chat</span>
      </button>
    </nav>
  )
}

/** Bottom bar: list items drop into the basket as they're added, like a cart filling up */
// Each item animates once when it mounts, so only newly added items drop in
function Basket({ items, checked }: { items: string[]; checked: string[] }) {
  return (
    <Link to="/list" className="basket" aria-label={`Grocery list, ${items.length} items`}>
      {items.length === 0 && <span className="basket__empty">Your basket is empty</span>}
      {items.slice(0, 14).map((name) => (
        <span key={name} className={`basket__item ${checked.includes(name) ? 'basket__item--in' : ''}`}>
          {name}
        </span>
      ))}
      {items.length > 14 && <span className="basket__item">+{items.length - 14}</span>}
    </Link>
  )
}

export function Shell() {
  const s = useStore()
  // Links ending in #chat (or with ?chat) open the chat over the page
  useEffect(() => { if (window.location.hash === '#chat' || new URLSearchParams(window.location.search).has('chat')) s.openChat() }, []) // eslint-disable-line react-hooks/exhaustive-deps

  if (!s.profile) return <Navigate to="/welcome" replace />

  const list = groceryList(s.weeks, s.nextApproved, s.list)
  const names = list.all.map((i) => i.name)
  const left = names.filter((n) => !s.checked.includes(n)).length

  return (
    <div className="shell">
      <header className="topbar">
        <NavLink to="/" className="brand">Agent Grandma</NavLink>
        <Tabs className="tabs tabs--top" left={left} />
      </header>
      <main className="page">
        <Outlet />
      </main>
      <footer className="footbar">
        <Link to="/kitchen#household" className="footbar__cell">Household</Link>
        <Basket items={names} checked={s.checked} />
        <Link to="/list" className="footbar__cell footbar__total">{left} to buy · {money(list.cost)}</Link>
      </footer>
      <Tabs className="tabs tabs--bottom" left={left} />
      <Grandma />
      <ChatPanel />
    </div>
  )
}
