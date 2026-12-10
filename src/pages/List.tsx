import { useState } from 'react'
import { Icon } from '../components/Icon'
import { groceryList } from '../lib/list'
import { money } from '../lib/plan'
import { useStore } from '../state/store'

export function List() {
  const s = useStore()
  const [text, setText] = useState('')
  const list = groceryList(s.weeks, s.nextApproved, s.list)
  const inBasket = list.all.filter((i) => s.checked.includes(i.name))
  const left = list.all.length - inBasket.length

  const add = () => {
    const items = text.split(',').map((x) => x.trim()).filter(Boolean)
    if (items.length) s.addToList(items)
    setText('')
  }

  return (
    <div className="list">
      <h1 className="page-title">Grocery list</h1>

      <ul className="stats stats--4">
        <li><strong>{left}</strong>left to buy</li>
        <li><strong>{inBasket.length}</strong>in the basket</li>
        <li><strong>{money(list.cost)}</strong>estimated total</li>
        <li><strong>{money(list.saved)}</strong>saved with deals</li>
      </ul>

      <div className="split">
        <div className="split__main">
          {list.sections.map((sec) => (
            <section key={sec.id} aria-labelledby={`sec-${sec.id}`}>
              <h2 id={`sec-${sec.id}`} className="bar">{sec.title}</h2>
              <ul className="rows">
                {sec.items.map((i) => {
                  const on = s.checked.includes(i.name)
                  return (
                    <li key={i.name} className={`row list-item ${on ? 'list-item--on' : ''}`}>
                      <button className="check" role="checkbox" aria-checked={on} aria-label={`${i.name} in the basket`} onClick={() => s.toggleChecked(i.name)}>
                        {on && <Icon name="check" size={16} />}
                      </button>
                      <span className="list-item__text">
                        <span className="row__name">{i.name}</span>
                        {i.for.length > 0 && <span>For {i.for.join(', ').toLowerCase()}</span>}
                      </span>
                      {i.deal && (
                        <button className={`chip chip--deal ${i.dealKey && s.clipped.includes(i.dealKey) ? 'chip--clipped' : ''}`}
                          onClick={() => i.dealKey && s.clip(i.dealKey)} disabled={!!i.dealKey && s.clipped.includes(i.dealKey)}>
                          <Icon name="tag" size={12} />{i.dealKey && s.clipped.includes(i.dealKey) ? 'Clipped' : `${i.deal} at ${i.store}`}
                        </button>
                      )}
                      {i.price !== undefined && <span className="list-item__price">{money(i.price - i.save)}</span>}
                      {sec.id === 'you' && (
                        <button className="icon-btn" aria-label={`Remove ${i.name}`} onClick={() => s.removeFromList(i.name)}><Icon name="close" size={16} /></button>
                      )}
                    </li>
                  )
                })}
              </ul>
              {sec.id === 'you' && (
                <form className="add-row" onSubmit={(e) => { e.preventDefault(); add() }}>
                  <input value={text} onChange={(e) => setText(e.target.value)} placeholder="Add an item, like coffee or dish soap" aria-label="Add an item" />
                  <button className="btn btn--primary" type="submit" disabled={!text.trim()}><Icon name="plus" size={14} />Add</button>
                </form>
              )}
            </section>
          ))}
          {!s.nextApproved && (
            <p className="note">Next week's groceries join the list once you approve next week's plan.</p>
          )}
        </div>

        <aside className="split__side" aria-labelledby="basket">
          <h2 id="basket" className="bar">Basket</h2>
          <div className="cart">
            <div className="cart__items">
              {inBasket.map((i) => <span key={i.name} className="cart__item">{i.name}</span>)}
            </div>
            <svg className="cart__basket" viewBox="0 0 240 120" aria-hidden="true">
              <path d="M10 20h220l-22 92H32L10 20z" fill="#fff" stroke="currentColor" strokeWidth="2" />
              {[50, 90, 130, 170, 210].map((x) => <path key={x} d={`M${x - 18} 20l${x < 120 ? 6 : -6} 92`} stroke="currentColor" strokeWidth="1.5" />)}
              <path d="M18 54h204M26 86h188" stroke="currentColor" strokeWidth="1.5" />
            </svg>
            <p className="cart__count">{inBasket.length ? `${inBasket.length} of ${list.all.length} in the basket` : 'Tick items as they go in the basket'}</p>
          </div>
        </aside>
      </div>
    </div>
  )
}
