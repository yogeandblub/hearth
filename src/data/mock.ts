// Mock data shaped like what the agent will produce. Swap for real data later.
import type { Deal, PantryItem, PlannedMeal, Profile, Recipe } from './types'

// Sample household, used by "Skip with a sample household" on onboarding
export const sampleProfile: Profile = {
  people: 2,
  meals: ['Breakfast', 'Lunch', 'Dinner'],
  likes: ['lemon', 'mediterranean', 'quick', 'vegetarian'],
  avoid: ['mushrooms'],
  busyDays: [1, 3], // Tuesday, Thursday
  busyMinutes: 30,
  ratings: { 'lemony-pasta': 5, 'black-bean-tacos': 4, 'tomato-soup': 3 },
  budget: 90,
  notes: ['Weeknights are rushed; weekends have time to cook'],
}

// Choices offered during onboarding. Keys match recipe tags or ingredient keys.
export const tasteOptions = ['lemon', 'mediterranean', 'vegetarian', 'quick', 'mexican', 'japanese', 'indian', 'pasta', 'soup', 'eggs', 'chicken', 'salmon', 'rice', 'comfort', 'one-pot', 'sheet-pan']
export const avoidOptions = ['mushrooms', 'chicken', 'salmon', 'eggs', 'feta', 'cheddar', 'parmesan', 'chickpeas', 'black-beans', 'spinach', 'pasta', 'rice']

export const pantry: Record<string, PantryItem> = {
  chicken: { name: 'Chicken thighs', expiresInDays: 2 },
  spinach: { name: 'Spinach', expiresInDays: 1 },
  feta: { name: 'Feta', expiresInDays: 6 },
  eggs: { name: 'Eggs', expiresInDays: 12 },
  lemon: { name: 'Lemons' },
  garlic: { name: 'Garlic' },
  potatoes: { name: 'Potatoes' },
  'olive-oil': { name: 'Olive oil' },
  oregano: { name: 'Dried oregano' },
  onion: { name: 'Onions' },
  milk: { name: 'Milk', expiresInDays: 4 },
  rice: { name: 'Rice' },
  miso: { name: 'White miso' },
  sesame: { name: 'Sesame seeds' },
  chickpeas: { name: 'Chickpeas' },
  'curry-paste': { name: 'Curry paste' },
  oats: { name: 'Rolled oats' },
  honey: { name: 'Honey' },
  yogurt: { name: 'Greek yogurt', expiresInDays: 3 },
  walnuts: { name: 'Walnuts' },
  tortillas: { name: 'Tortillas' },
  hummus: { name: 'Hummus', expiresInDays: 5 },
  pasta: { name: 'Spaghetti' },
  parmesan: { name: 'Parmesan' },
  'black-beans': { name: 'Black beans' },
  tomatoes: { name: 'Canned tomatoes' },
  bread: { name: 'Sourdough', expiresInDays: 2 },
  cheddar: { name: 'Cheddar' },
  'soy-sauce': { name: 'Soy sauce' },
  peas: { name: 'Frozen peas' },
}

export const deals: Deal[] = [
  { key: 'salmon', store: 'Market Basket', save: '$4.00 off', amount: 4 },
  { key: 'coconut-milk', store: 'Stop & Shop', save: '$0.75 off', amount: 0.75 },
  { key: 'berries', store: 'Market Basket', save: '2 for $6', amount: 2 },
  { key: 'limes', store: 'Stop & Shop', save: '5 for $2', amount: 1 },
]

// Typical shelf prices for items the household usually has to buy
export const prices: Record<string, number> = {
  salmon: 12, 'green-beans': 2.5, scallions: 1.2, 'coconut-milk': 2.25, berries: 5,
  cucumber: 1, cabbage: 2, limes: 2.5, mushrooms: 3,
}

const i = (key: string, name: string, qty: string) => ({ key, name, qty })

export const recipes: Recipe[] = [
  {
    id: 'lemon-chicken', name: 'Sheet-pan lemon chicken', minutes: 25, servings: 2, tint: '#F3E3B5',
    tags: ['lemon', 'chicken', 'mediterranean', 'sheet-pan', 'quick'],
    ingredients: [i('chicken', 'Chicken thighs', '4'), i('lemon', 'Lemon', '1'), i('garlic', 'Garlic', '3 cloves'), i('potatoes', 'Potatoes', '400 g'), i('green-beans', 'Green beans', '200 g'), i('olive-oil', 'Olive oil', '2 tbsp'), i('oregano', 'Dried oregano', '1 tsp')],
    steps: ['Heat the oven to 220°C.', 'Toss halved potatoes with oil, salt and oregano; roast 10 minutes.', 'Add chicken, lemon slices, garlic and green beans to the tray.', 'Roast 15 minutes until the chicken is cooked through. Squeeze the roasted lemon over everything.'],
  },
  {
    id: 'spinach-frittata', name: 'Spinach and feta frittata', minutes: 20, servings: 2, tint: '#DCEBCF',
    tags: ['eggs', 'spinach', 'vegetarian', 'mediterranean', 'quick'],
    ingredients: [i('eggs', 'Eggs', '6'), i('spinach', 'Spinach', '150 g'), i('feta', 'Feta', '80 g'), i('onion', 'Onion', '1'), i('milk', 'Milk', '3 tbsp')],
    steps: ['Soften sliced onion in an oven-safe pan.', 'Wilt the spinach in the pan.', 'Whisk eggs with milk, pour over, crumble in feta.', 'Cook 5 minutes, then finish under the grill until set.'],
  },
  {
    id: 'miso-salmon', name: 'Miso-glazed salmon and rice', minutes: 30, servings: 2, tint: '#F5D6C6',
    tags: ['salmon', 'japanese', 'rice', 'quick'],
    ingredients: [i('salmon', 'Salmon fillets', '2'), i('miso', 'White miso', '2 tbsp'), i('honey', 'Honey', '1 tbsp'), i('rice', 'Rice', '150 g'), i('scallions', 'Scallions', '3'), i('sesame', 'Sesame seeds', '1 tsp')],
    steps: ['Start the rice.', 'Mix miso and honey; brush over the salmon.', 'Roast at 200°C for 12 minutes.', 'Serve over rice with scallions and sesame.'],
  },
  {
    id: 'chickpea-curry', name: 'Chickpea and spinach curry', minutes: 35, servings: 3, tint: '#F2D59B',
    tags: ['vegetarian', 'curry', 'indian', 'one-pot', 'spinach'],
    ingredients: [i('chickpeas', 'Chickpeas', '2 cans'), i('coconut-milk', 'Coconut milk', '1 can'), i('spinach', 'Spinach', '100 g'), i('onion', 'Onion', '1'), i('garlic', 'Garlic', '2 cloves'), i('curry-paste', 'Curry paste', '2 tbsp'), i('rice', 'Rice', '150 g')],
    steps: ['Fry onion and garlic until soft.', 'Stir in curry paste for a minute.', 'Add chickpeas and coconut milk; simmer 15 minutes.', 'Stir in spinach and serve with rice.'],
  },
  {
    id: 'overnight-oats', name: 'Overnight oats with berries', minutes: 5, servings: 2, tint: '#E7DDF0',
    tags: ['breakfast', 'oats', 'quick', 'vegetarian'],
    ingredients: [i('oats', 'Rolled oats', '100 g'), i('milk', 'Milk', '250 ml'), i('berries', 'Mixed berries', '150 g'), i('honey', 'Honey', '1 tbsp')],
    steps: ['Mix oats and milk in two jars.', 'Refrigerate overnight.', 'Top with berries and honey.'],
  },
  {
    id: 'yogurt-bowl', name: 'Yogurt, honey and walnut bowl', minutes: 5, servings: 2, tint: '#F4EBDD',
    tags: ['breakfast', 'yogurt', 'quick', 'vegetarian', 'mediterranean'],
    ingredients: [i('yogurt', 'Greek yogurt', '300 g'), i('honey', 'Honey', '2 tbsp'), i('walnuts', 'Walnuts', '40 g')],
    steps: ['Spoon yogurt into bowls.', 'Top with walnuts and honey.'],
  },
  {
    id: 'hummus-wraps', name: 'Hummus and veggie wraps', minutes: 10, servings: 2, tint: '#E3E8CF',
    tags: ['lunch', 'vegetarian', 'quick', 'mediterranean'],
    ingredients: [i('tortillas', 'Tortillas', '2'), i('hummus', 'Hummus', '4 tbsp'), i('spinach', 'Spinach', '1 handful'), i('feta', 'Feta', '40 g'), i('cucumber', 'Cucumber', '1')],
    steps: ['Spread hummus over the tortillas.', 'Layer spinach, sliced cucumber and feta.', 'Roll tightly and halve.'],
  },
  {
    id: 'lemony-pasta', name: 'Lemony garlic pasta', minutes: 20, servings: 2, tint: '#F6EBB4',
    tags: ['lemon', 'pasta', 'garlic', 'vegetarian', 'quick', 'mediterranean'],
    ingredients: [i('pasta', 'Spaghetti', '200 g'), i('lemon', 'Lemon', '1'), i('garlic', 'Garlic', '3 cloves'), i('parmesan', 'Parmesan', '40 g'), i('olive-oil', 'Olive oil', '3 tbsp')],
    steps: ['Cook the pasta.', 'Gently fry garlic in oil.', 'Toss pasta with garlic oil, lemon zest and juice, parmesan and pasta water.'],
  },
  {
    id: 'black-bean-tacos', name: 'Black bean tacos with lime slaw', minutes: 25, servings: 2, tint: '#D9E6D2',
    tags: ['mexican', 'vegetarian', 'beans', 'lime', 'quick'],
    ingredients: [i('black-beans', 'Black beans', '1 can'), i('tortillas', 'Tortillas', '6'), i('cabbage', 'Red cabbage', '1/4'), i('limes', 'Limes', '2'), i('feta', 'Feta', '40 g')],
    steps: ['Warm and season the beans.', 'Shred cabbage and toss with lime juice and salt.', 'Fill warm tortillas with beans, slaw and crumbled feta.'],
  },
  {
    id: 'tomato-soup', name: 'Roasted tomato soup and grilled cheese', minutes: 40, servings: 2, tint: '#F3C9B8',
    tags: ['soup', 'comfort', 'vegetarian'],
    ingredients: [i('tomatoes', 'Canned tomatoes', '2 cans'), i('onion', 'Onion', '1'), i('garlic', 'Garlic', '2 cloves'), i('bread', 'Sourdough', '4 slices'), i('cheddar', 'Cheddar', '80 g')],
    steps: ['Roast onion and garlic.', 'Simmer with tomatoes for 15 minutes, then blend.', 'Toast sourdough with cheddar in a pan.'],
  },
  {
    id: 'fried-rice', name: 'Egg fried rice with peas', minutes: 15, servings: 2, tint: '#F1E2B8',
    tags: ['lunch', 'rice', 'eggs', 'quick'],
    ingredients: [i('rice', 'Cooked rice', '2 cups'), i('eggs', 'Eggs', '2'), i('peas', 'Frozen peas', '1 cup'), i('soy-sauce', 'Soy sauce', '2 tbsp'), i('scallions', 'Scallions', '2')],
    steps: ['Scramble the eggs and set aside.', 'Fry rice and peas over high heat.', 'Add soy sauce and eggs; finish with scallions.'],
  },
  {
    id: 'lemon-shakshuka', name: 'Lemony greens shakshuka', minutes: 30, servings: 2, tint: '#D6E7C4',
    tags: ['eggs', 'spinach', 'lemon', 'vegetarian', 'mediterranean'],
    ingredients: [i('eggs', 'Eggs', '4'), i('spinach', 'Spinach', '150 g'), i('lemon', 'Lemon', '1'), i('onion', 'Onion', '1'), i('feta', 'Feta', '60 g'), i('garlic', 'Garlic', '2 cloves')],
    steps: ['Soften onion and garlic.', 'Wilt spinach with lemon zest.', 'Make wells and crack in the eggs; cover until set.', 'Finish with feta and lemon juice.'],
  },
]

export const recipeById = (id: string) => recipes.find((r) => r.id === id)

// Week plan, Monday = 0
export const plan: PlannedMeal[][] = [
  [{ slot: 'Breakfast', recipeId: 'yogurt-bowl' }, { slot: 'Dinner', recipeId: 'chickpea-curry' }],
  [{ slot: 'Breakfast', recipeId: 'overnight-oats' }, { slot: 'Lunch', recipeId: 'hummus-wraps' }, { slot: 'Dinner', recipeId: 'lemon-chicken' }],
  [{ slot: 'Breakfast', recipeId: 'spinach-frittata' }, { slot: 'Lunch', recipeId: 'fried-rice' }, { slot: 'Dinner', recipeId: 'lemon-shakshuka' }],
  [{ slot: 'Breakfast', recipeId: 'yogurt-bowl' }, { slot: 'Dinner', recipeId: 'miso-salmon' }],
  [{ slot: 'Lunch', recipeId: 'hummus-wraps' }, { slot: 'Dinner', recipeId: 'black-bean-tacos' }],
  [{ slot: 'Breakfast', recipeId: 'spinach-frittata' }, { slot: 'Dinner', recipeId: 'tomato-soup' }],
  [{ slot: 'Breakfast', recipeId: 'overnight-oats' }, { slot: 'Dinner', recipeId: 'lemony-pasta' }],
]

// Next week, drafted by the agent and waiting for approval
export const nextPlan: PlannedMeal[][] = [
  [{ slot: 'Breakfast', recipeId: 'overnight-oats' }, { slot: 'Dinner', recipeId: 'lemony-pasta' }],
  [{ slot: 'Lunch', recipeId: 'hummus-wraps' }, { slot: 'Dinner', recipeId: 'fried-rice' }],
  [{ slot: 'Breakfast', recipeId: 'yogurt-bowl' }, { slot: 'Dinner', recipeId: 'chickpea-curry' }],
  [{ slot: 'Dinner', recipeId: 'spinach-frittata' }],
  [{ slot: 'Lunch', recipeId: 'hummus-wraps' }, { slot: 'Dinner', recipeId: 'miso-salmon' }],
  [{ slot: 'Breakfast', recipeId: 'lemon-shakshuka' }, { slot: 'Dinner', recipeId: 'black-bean-tacos' }],
  [{ slot: 'Breakfast', recipeId: 'yogurt-bowl' }, { slot: 'Dinner', recipeId: 'lemon-chicken' }],
]

export const week = { spent: 64, saved: 11.5 }
