# Agent Grandma

Agentic kitchen app (responsive web first, phone layout via CSS). The agent plans meals daily and weekly, writes recipes and grocery lists, collects coupons; the user approves anything that spends money or changes the week.

- Concept and flows (Figma): https://www.figma.com/design/s4SQwqApXLH2csYyEfSJtm
- Stack: React + Vite + TypeScript, react-router. Mock data in `src/data/mock.ts` stands in for the agent.
- Build order of tabs: Home (done) → Plan (done) → List → Kitchen. Chat (done) opens over any page from its tab; `#chat` on any URL opens it.
- Shared state lives in `src/state/store.tsx` (both weeks, approvals, grocery list, chat) and is saved to localStorage. Every page reads plans from the store, never straight from mock data.
- Chat agent is rule-based (`src/lib/agent.ts` `respond()`); replies are action cards that change real state. Swap it for an LLM behind a server later; the site is static on GitHub Pages, so no API keys in the client.

## Design rules (from the designer)
- No small titles or subtitles above or below headings, and no gray supporting text. Hierarchy comes from size and weight in ink colour.
- No emoji in UI, copy or layer names. Icons are SVG (`src/components/Icon.tsx`).
- Sans-serif only.
- "Why it was picked" reasons are computed from data (`src/lib/why.ts`), never hardcoded strings.
