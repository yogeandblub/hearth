# Hearth

Agentic kitchen app (responsive web first, phone layout via CSS). The agent plans meals daily and weekly, writes recipes and grocery lists, collects coupons; the user approves anything that spends money or changes the week.

- Concept, flows and screens (Figma): https://www.figma.com/design/s4SQwqApXLH2csYyEfSJtm. The page "Redesign: grid" holds captures of the website; "iOS kit" holds the iPhone app's design kit.
- Stack: React + Vite + TypeScript, react-router. Hosted on Cloudflare as one Worker (`cloudflare.config.ts`): the Vite build is served as static assets with single-page fallback, and only `/api/*` runs `worker/index.ts`.
- Live: https://hearth.cdantonio-portfolio.workers.dev. Pushing to main deploys via `.github/workflows/deploy.yml` (needs repo secrets `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`, variable `SITE_URL`). Manual deploy: `npx cf deploy`. The old GitHub Pages address only forwards to the live site, and `legacy-redirect/` (deployed by hand) keeps the old agent-grandma address redirecting here. Mock data in `src/data/mock.ts` (recipes, pantry, deals) stands in for real sources.
- Pages: Welcome (onboarding, outside the shell) → Home, Plan, List, Kitchen, Recipe. Chat opens over any page from its tab; `#chat` or `?chat` on a URL opens it.
- Visual language: square 1px black grid, condensed bold uppercase display type, instant invert on hover. Motion notes from the reference site are in `docs/reference-onlybags-motion.md`.

## iPhone app (`ios/`, in progress)
- Native SwiftUI, iPhone only, iOS 18+. The website is being retired, but its Worker stays because it serves `/api/chat`. Planning logic in `src/lib/` gets ported to Swift; never put the OpenAI key in the app.
- Product focus: meal planning with Grandma, plus the digital pantry and spoilage tracking (what's at home, what to use soon). The older Handy Pantry ideas (drag-and-drop recipes, camera cut-outs) are retired.
- `ios/Hearth.xcodeproj` uses a folder-synced group: new Swift files under `ios/Hearth/` join the target without editing the project file.
- Colour (`DesignSystem/Palette.swift`): indigo is the ink and the action colour, never black or gray; magenta is Grandma alone, and her pale tint `blush` marks what she says; cool `mist` page.
- Type (`DesignSystem/Type.swift`): SF Pro, bold for headings, no rounded or bubbly display type. SF Mono (`hearthData`, `hearthNumber`) for data: minutes, prices, days left, chip labels. All Dynamic Type.
- Spacing (`Space` in `DesignSystem/Type.swift`): every gap and padding between things uses the scale xs 4, s 8, m 12, l 16, xl 20 (screen edges, full card padding), xxl 24, xxxl 32. Cards in a list are m apart, blocks on a screen l, section titles sit xxl below what's above them. No one-off numbers; components keep their own inner padding (chips, buttons, bubbles, stickers). Lists use `contentMargins(.horizontal, Space.xl)` so they line up with the rest.
- Captions: SF Mono uppercase is for data and labels (minutes, prices, days left, chips). Sentences and ingredient captions ("For black bean tacos", "In 4 recipes", "$1 off at Market Basket") are normal case in `hearthCaption`.
- Surfaces (`DesignSystem/Surface.swift`): white objects on the mist page with a soft two-layer indigo-tinted shadow (`softShadow`); the most important cards use `insetCard()` (hairline inner border). No hard offset shadows.
- Motion: springs, and bursts (`Components/Burst.swift`). Tapping the household avatar in Your kitchen bursts out Grandma's stickers from behind it. Stickers may tilt; reference designs are tactile and collectible. Respect Reduce Motion (fade instead of fly). (The ingredient burst over recipe photos was tried and removed.)
- Achievement stickers (`Logic/Achievements.swift`, `Components/StickerArt.swift`): 14 stickers Grandma awards, drawn like produce labels (die-cut white edge, bold shape: round, oval, tall, lemon or tag; inner ring, a symbol in a disc, a name curving under the ring, a code and sometimes a barcode). Original artwork in the spirit of fruit-label sticker sheets, never copies. They keep their bright colours in dark mode and never use magenta. Each is earned when a counter reaches its goal; `AppStore` bumps counters from real actions (approve a week, under budget, five vegetarian dinners, use up, clip, photo, accepted swap, pantry add, calendar linked, basket check-off, chat). Stored as `Data.progress` (optional, so old saves load); never rename a `Counter` raw value. Your kitchen shows up to five (`KitchenProgress.maxFeatured`) bursting from the avatar, picked in the sticker book below it (earned in colour, locked as dashed outlines with "2 OF 4"); with none picked, the five most recent show.
- Photos: `Components/RecipePhoto.swift` shows the user's own photo (picked on the recipe page, saved as a JPEG in Application Support), a web photo (with loading and failure fallback), or the recipe's own colour and a symbol when there is none.
- Structure:
  - `Model/`: types and the sample catalogue (recipes, deals, prices, pantry), ported from `src/data/`
  - `Logic/`: dates, `Planner` (coverage, why-picked reasons, alternatives, week drafting, groceries), suggestions and the grocery list, `AppStore` (one `@Observable` store saved as JSON in Application Support), `GrandmaAgent` (the Worker's `/api/chat`) and `GrandmaRules` (offline fallback)
  - `Screens/`: Onboarding, Today, Plan, List, Pantry, Recipe, Chat, Household ("Your kitchen")
- Placement: Today = tonight's meal, Grandma's "needs your OK", the day's meals, budget, use soon. Plan = both weeks, swap/add from ranked alternatives, approve next week. List = grocery sections, coupons, own items, share. Pantry = soonest to spoil first, add with expiry, swipe for used up or "cook with it". Recipe = why picked, missing vs at home, add missing to list, steps, own photo. Grandma is an action in the tab bar, in her own circle at the trailing end (the iOS 26 search-role tab, drawn in full colour). Selecting her opens chat over the current tab without switching tabs.
- Plan is a calendar: month and year with a menu to jump weeks, a calendar button, and a swipeable week strip (tangerine dot = busy night) pinned at the top; below, an agenda that starts at today (past days are left out) and always opens at the top. Each day is a card with the date on the left and rows for busy time and meals; the tinted square on a meal row swaps it, on an empty slot adds one. Tapping a day in the strip scrolls the agenda to it. Next week follows with Grandma's approve card.
- Google Calendar (`Logic/GoogleCalendar.swift`, `Screens/CalendarViews.swift`): the calendar button opens a sheet to connect Google Calendar or use a sample calendar. Sign-in is OAuth for installed apps with PKCE in `WebAuthenticationSession`, scope `calendar.freebusy` only (no event titles); the refresh token lives in the Keychain, never in the JSON file or the Worker. `GoogleConfig.clientID` holds the iOS OAuth client ID (public; iOS clients have no secret); empty means only the sample calendar is offered. `BusyNights.isBusyEvening` is the busy-night rule (same default as the web). `Household(profile:calendar:)` merges calendar busy nights with the ones from onboarding; a new reading redrafts next week unless approved, and Plan re-syncs when the last reading is over 30 minutes old.
- `Planner.similarity` scores two recipes 0–1 from shared tags (60%) and ingredients (40%), ignoring near-universal tags ("quick", "vegetarian") and staples (garlic, oil, onion). 0.5 and up counts as "similar to a recipe you rated highly". The website's `similarity()` in `src/lib/why.ts` is still a stub.
- The Kit screen (design gallery) is compiled into debug builds only and is not in the tab bar; open it with `-tab kit`.
- The kit is mirrored in Figma on the "iOS kit" page: variables (`Hearth iOS / Color` with Light and Dark modes, Primitives, Metrics, each with its SwiftUI name as iOS code syntax), text and shadow styles, and components. Icons there are vector stand-ins named after their SF Symbols, and IBM Plex Mono stands in for SF Mono. Keep both in step when the kit changes.
- Debug launch arguments for simulator screenshots: `-tab today|plan|list|pantry|chat|kit` (kit opens the gallery), `-sample YES` (skip onboarding with the sample household), `-kitchen YES`, `-sampleCalendar YES`, `-calendar YES` (opens the calendar sheet), `-week next` (strip starts on next week), `-recipe <id>`, `-ask "<message>"` (sends a chat message), `-kit "<Section>"`, `-kitSkip <n>` (kit sticker grid skips the first n), `-burst YES`, `-stickers YES` (sample sticker progress), `-sticker <id>` (opens a sticker in Your kitchen).

## How personalisation works
- Onboarding is deliberately short: who you cook for, which meals, which nights are busy. Everything else is learned in chat.
- The profile (`Profile` in `src/data/types.ts`) holds likes, avoids, busy nights, weeknight minutes, budget, ratings and notes. `householdOf(profile, calendar)` merges profile busy days with calendar busy nights.
- Planning: `src/lib/plan.ts` `draftWeek` scores recipes with `src/lib/why.ts` reasons. `src/lib/nudges.ts` produces the "Needs your OK" suggestions. Changing the profile or calendar redrafts next week unless it is already approved.

## State
- `src/state/store.tsx` holds profile, calendar, both weeks, approvals, list, coupons and chat, saved to localStorage under `hearth:v3`. Bump the key when the stored shape changes.
- Every page reads plans from the store, never straight from mock data.

## Chat agent
- `src/lib/llm.ts` `askAgent()` calls OpenAI through `/api/chat`, with tools (`update_profile`, `suggest_recipes`, `propose_swap`, `propose_list_add`, `propose_approve_next_week`). Replies become action cards that change real state.
- `/api/chat` is handled by `worker/index.ts`, which calls the OpenAI Responses API (current models refuse function tools on Chat Completions) and translates both ways, so `llm.ts` keeps the Chat Completions shape (`messages`/`tools` in, `content`/`tool_calls` out). Model and reasoning effort are text bindings in `cloudflare.config.ts` (`gpt-6.2-sol`, `low`). Locally, `npm run dev` runs that Worker inside Vite (Cloudflare Vite plugin) and reads `OPENAI_API_KEY` from `.env.local`, which git ignores. Live, the key is a Cloudflare Worker secret. The Worker refuses posts from other sites, caps message count and output tokens, and throttles per IP.
- Never put the key in client code, a `VITE_` variable, a commit or a build. If no endpoint answers, chat falls back to the rule-based `learn()` / `respond()` in `src/lib/agent.ts`.

## Google Calendar
- `src/lib/gcal.ts` reads free/busy only (scope `calendar.freebusy`) through Google Identity Services. It needs `VITE_GOOGLE_CLIENT_ID` (public). Authorised origins: `http://localhost:5173` and `https://hearth.cdantonio-portfolio.workers.dev`.
- Without a client ID the UI offers a sample calendar. `isBusyEvening()` decides what counts as a busy night.

## Keeping docs current
- Update `README.md` in the same change whenever the repo changes significantly: a new or removed page or feature, a change to how to run, build, deploy or configure it (env vars, secrets, hosting), or a new dependency on an outside service. Keep this file in step too.

## Design rules for the website (from the designer)
- No small titles or subtitles above or below headings, and no gray supporting text. Hierarchy comes from size and weight in ink colour.
- No emoji in UI, copy or layer names. Icons are SVG (`src/components/Icon.tsx`).
- Sans-serif only.
- Food is never tilted.
- "Why it was picked" reasons are computed from data (`src/lib/why.ts`), never hardcoded strings.

