# Hearth

Agentic kitchen app (responsive web first, phone layout via CSS). The agent plans meals daily and weekly, writes recipes and grocery lists, collects coupons; the user approves anything that spends money or changes the week.

- Concept, flows and screens (Figma): https://www.figma.com/design/s4SQwqApXLH2csYyEfSJtm. The page "Redesign: grid" holds captures of the current build.
- Stack: React + Vite + TypeScript, react-router. Hosted on Cloudflare as one Worker (`cloudflare.config.ts`): the Vite build is served as static assets with single-page fallback, and only `/api/*` runs `worker/index.ts`.
- Live: https://hearth.cdantonio-portfolio.workers.dev. Pushing to main deploys via `.github/workflows/deploy.yml` (needs repo secrets `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`, variable `SITE_URL`). Manual deploy: `npx cf deploy`. The old GitHub Pages address only forwards to the live site, and `legacy-redirect/` (deployed by hand) keeps the old agent-grandma address redirecting here. Mock data in `src/data/mock.ts` (recipes, pantry, deals) stands in for real sources.
- Pages: Welcome (onboarding, outside the shell) → Home, Plan, List, Kitchen, Recipe. Chat opens over any page from its tab; `#chat` or `?chat` on a URL opens it.
- Visual language: square 1px black grid, condensed bold uppercase display type, instant invert on hover. Motion notes from the reference site are in `docs/reference-onlybags-motion.md`.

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

## Design rules (from the designer)
- No small titles or subtitles above or below headings, and no gray supporting text. Hierarchy comes from size and weight in ink colour.
- No emoji in UI, copy or layer names. Icons are SVG (`src/components/Icon.tsx`).
- Sans-serif only.
- Food is never tilted.
- "Why it was picked" reasons are computed from data (`src/lib/why.ts`), never hardcoded strings.

