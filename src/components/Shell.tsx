import { useEffect } from 'react'
import { NavLink, Outlet } from 'react-router-dom'
import { useStore } from '../state/store'
import { ChatPanel } from './ChatPanel'
import { Icon, type IconName } from './Icon'

// List and Kitchen come next, in order.
const tabs: { label: string; to?: string; icon: IconName }[] = [
  { label: 'Home', to: '/', icon: 'home' },
  { label: 'Plan', to: '/plan', icon: 'plan' },
  { label: 'List', icon: 'list' },
  { label: 'Kitchen', icon: 'kitchen' },
]

function Tabs({ className }: { className: string }) {
  const { openChat, chatOpen } = useStore()
  return (
    <nav className={className} aria-label="Main">
      {tabs.map((t) =>
        t.to ? (
          <NavLink key={t.label} to={t.to} end={t.to === '/'} className="tab">
            <Icon name={t.icon} size={20} />
            <span>{t.label}</span>
          </NavLink>
        ) : (
          <span key={t.label} className="tab tab--soon" aria-disabled="true" title="Coming next">
            <Icon name={t.icon} size={20} />
            <span>{t.label}</span>
          </span>
        ),
      )}
      <button className={`tab tab--chat ${chatOpen ? 'active' : ''}`} onClick={() => openChat()} aria-haspopup="dialog">
        <Icon name="chat" size={20} />
        <span>Chat</span>
      </button>
    </nav>
  )
}

export function Shell() {
  const { openChat } = useStore()
  // Links ending in #chat open the chat over the page
  useEffect(() => { if (window.location.hash === '#chat') openChat() }, []) // eslint-disable-line react-hooks/exhaustive-deps

  return (
    <div className="shell">
      <header className="topbar">
        <NavLink to="/" className="brand">
          <span className="brand__mark"><Icon name="spark" size={16} /></span>
          Agent Grandma
        </NavLink>
        <Tabs className="tabs tabs--top" />
      </header>
      <main className="page">
        <Outlet />
      </main>
      <Tabs className="tabs tabs--bottom" />
      <ChatPanel />
    </div>
  )
}
