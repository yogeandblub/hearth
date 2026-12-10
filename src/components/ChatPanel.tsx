import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import { recipeById } from '../data/mock'
import { learn, respond, suggestions } from '../lib/agent'
import { askAgent } from '../lib/llm'
import { useStore, type Card, type Message } from '../state/store'
import { Icon } from './Icon'
import { CoverageChip, FoodArt } from './MealCard'

function ActionCard({ card, message, index }: { card: Card; message: Message; index: number }) {
  const s = useStore()
  const done = 'done' in card && card.done
  const finish = () => s.markCardDone(message.id, index)

  if (card.type === 'approve-week') {
    return (
      <div className="chat-card">
        <button className="btn btn--primary" disabled={done || s.nextApproved}
          onClick={() => { s.approveNext(); finish() }}>
          <Icon name="check" size={16} />{done || s.nextApproved ? 'Next week approved' : 'Approve next week'}
        </button>
      </div>
    )
  }
  if (card.type === 'learned') {
    return (
      <div className="chat-card chat-card--learned">
        <span className="chat-card__label"><Icon name="spark" size={14} />Saved to your household</span>
        <ul>{card.facts.map((f) => <li key={f}>{f}</li>)}</ul>
      </div>
    )
  }
  if (card.type === 'list-add') {
    return (
      <div className="chat-card">
        <button className="btn btn--primary" disabled={done} onClick={() => { s.addToList(card.items); finish() }}>
          <Icon name={done ? 'check' : 'plus'} size={16} />{done ? 'Added to your list' : `Add ${card.items.length} to list`}
        </button>
      </div>
    )
  }

  const recipe = recipeById(card.recipeId)!
  const href = `/recipe/${recipe.id}?day=${card.day}&week=${card.week}${card.slot ? `&slot=${card.slot}` : ''}`
  return (
    <div className="chat-card chat-card--recipe">
      <Link to={href} className="chat-card__main" onClick={() => s.closeChat()}>
        <FoodArt recipe={recipe} className="food-art--tiny" />
        <span className="chat-card__text">
          <strong>{recipe.name}</strong>
          {card.note && <span>{card.note}</span>}
        </span>
      </Link>
      <div className="chat-card__foot">
        <CoverageChip recipe={recipe} />
        {card.type === 'swap' && (
          <button className="btn btn--small btn--primary" disabled={done}
            onClick={() => { s.setMeal(card.week, card.day, card.slot, card.recipeId); finish() }}>
            <Icon name={done ? 'check' : 'plus'} size={14} />{done ? 'Swapped in' : 'Swap in'}
          </button>
        )}
      </div>
    </div>
  )
}

export function ChatPanel() {
  const s = useStore()
  const [text, setText] = useState('')
  const [thinking, setThinking] = useState(false)
  const end = useRef<HTMLDivElement>(null)
  const input = useRef<HTMLTextAreaElement>(null)

  useEffect(() => {
    if (!s.chatOpen) return
    setText(s.chatDraft)
    input.current?.focus()
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && s.closeChat()
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [s.chatOpen, s.chatDraft])

  useEffect(() => { end.current?.scrollIntoView({ block: 'end' }) }, [s.messages.length, s.chatOpen, thinking])

  const send = async (value: string) => {
    const q = value.trim()
    if (!q || !s.household || thinking) return
    const mine: Message = { id: crypto.randomUUID(), from: 'you', text: q }
    s.pushMessage(mine)
    setText('')
    setThinking(true)
    try {
      // The model, when the server is there (local dev with a key in .env.local)
      const { message, patch } = await askAgent([...s.messages, mine], s.weeks, s.nextApproved, s.household)
      if (patch) s.updateProfile(patch)
      s.pushMessage(message)
    } catch {
      // Static site or no key: the rule-based agent, which still learns simple preferences
      const learned = learn(q, s.household.profile)
      if (learned) s.updateProfile(learned.patch)
      s.pushMessage(learned?.message ?? respond(q, { weeks: s.weeks, nextApproved: s.nextApproved, household: s.household }))
    } finally {
      setThinking(false)
    }
  }

  if (!s.chatOpen) return null
  return (
    <>
      <div className="chat-scrim" onClick={s.closeChat} />
      <aside className="chat" role="dialog" aria-label="Chat with your agent">
        <header className="chat__head">
          <span className="brand__mark"><Icon name="spark" size={16} /></span>
          <h2>Agent Grandma</h2>
          <button className="icon-btn" onClick={s.closeChat} aria-label="Close chat"><Icon name="close" size={20} /></button>
        </header>

        <div className="chat__log">
          {s.messages.map((m) => (
            <div key={m.id} className={`msg msg--${m.from}`}>
              <p className="msg__bubble">{m.text}</p>
              {m.cards?.map((c, i) => <ActionCard key={i} card={c} message={m} index={i} />)}
            </div>
          ))}
          {thinking && <div className="msg msg--agent"><p className="msg__bubble msg__bubble--thinking" aria-label="Agent is thinking"><span /><span /><span /></p></div>}
          <div ref={end} />
        </div>

        <div className="chat__suggest">
          {suggestions.map((q) => <button key={q} className="chip chip--button" onClick={() => send(q)}>{q}</button>)}
        </div>

        <form className="chat__compose" onSubmit={(e) => { e.preventDefault(); send(text) }}>
          <textarea ref={input} rows={1} value={text} placeholder="Ask your agent"
            onChange={(e) => setText(e.target.value)}
            onKeyDown={(e) => { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); send(text) } }} />
          <button className="send" type="submit" aria-label="Send" disabled={!text.trim()}><Icon name="send" size={18} /></button>
        </form>
      </aside>
    </>
  )
}
