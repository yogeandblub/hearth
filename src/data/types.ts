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

export interface Profile {
  household: string
  likes: string[]
  dislikes: string[]
  busyDays: number[] // 0 = Monday
  ratings: Record<string, number> // recipeId -> 1..5, from past meals
  budget: number
}

export interface Approval {
  id: string
  text: string
  action: string
  // Optional change to this week's plan when approved; day is relative to today
  effect?: { dayOffset: number; slot: Slot; recipeId: string }
}

export type Week = 'this' | 'next'
