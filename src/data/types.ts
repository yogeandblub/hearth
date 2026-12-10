export type Slot = 'Breakfast' | 'Lunch' | 'Dinner'

export interface Ingredient {
  key: string // matches a pantry key
  name: string
  qty: string
}

export interface Recipe {
  id: string
  name: string
  minutes: number
  servings: number
  tags: string[] // cuisine, main ingredient, style: used for preferences and similarity
  tint: string // placeholder image colour until real photos exist
  ingredients: Ingredient[]
  steps: string[]
}

export interface PantryItem {
  name: string
  expiresInDays?: number
}

export interface Deal {
  key: string
  store: string
  save: string
  amount: number // dollars saved
}

export interface PlannedMeal {
  slot: Slot
  recipeId: string
}

/** What the household told the agent during onboarding. Every plan starts from this. */
export interface Profile {
  people: number
  meals: Slot[] // which meals the agent plans
  likes: string[] // recipe tags
  avoid: string[] // recipe tags or ingredient keys never to plan
  busyDays: number[] // 0 = Monday; nights the household said are busy
  busyMinutes: number // longest cook time on a busy night
  ratings: Record<string, number> // recipeId -> 1..5; dishes they already love
  budget: number // dollars per week
  notes: string[] // things the agent learned in chat, in plain words ("cooks for a toddler", "loves spicy food")
}

/** Busy nights read from Google Calendar, per week */
export interface CalendarSync {
  source: 'google' | 'sample'
  busy: Record<Week, number[]>
  syncedAt: string // ISO time
}

/** Everything the planning logic needs to know about the household */
export interface Household {
  profile: Profile
  busy: Record<Week, number[]> // calendar nights merged with the ones they told us
}

/** Something the agent wants to do that needs the household's OK first */
export interface Approval {
  id: string
  text: string
  action: string
  effect?: { week: Week; day: number; slot: Slot; recipeId: string } // change to the plan
  clip?: string // deal key to clip
}

export type Week = 'this' | 'next'
