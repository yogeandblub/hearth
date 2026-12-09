// Week runs Monday (0) to Sunday (6), anchored to the real current week.
export const todayIndex = () => (new Date().getDay() + 6) % 7

export function dateFor(dayIndex: number): Date {
  const d = new Date()
  d.setDate(d.getDate() - todayIndex() + dayIndex)
  return d
}

export const longDate = (d: Date) =>
  d.toLocaleDateString(undefined, { weekday: 'long', month: 'long', day: 'numeric' })

export const shortDay = (d: Date) => d.toLocaleDateString(undefined, { weekday: 'short' })
export const dayName = (d: Date) => d.toLocaleDateString(undefined, { weekday: 'long' })
