import { NavLink, Outlet } from 'react-router-dom'
import { Icon, type IconName } from './Icon'

// Only Home is built so far; the other tabs come next, in order.
const tabs: { label: string; to?: string; icon: IconName }[] = [
  { label: 'Home', to: '/', icon: 'home' },
  { label: 'Plan', icon: 'plan' },
  { label: 'List', icon: 'list' },
  { label: 'Kitchen', icon: 'kitchen' },
]

function Tabs({ className }: { className: string }) {
  return (
    <nav className={className} aria-label="Main">
      {tabs.map((t) =>
        t.to ? (
          <NavLink key={t.label} to={t.to} end={false} className="tab">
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
    </nav>
  )
}

export function Shell() {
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
    </div>
  )
}
