# Hearth

A meal-planning app with a kitchen agent, Grandma, who plans your meals every day and every week, writes the grocery list and finds the deals. You approve anything that spends money or changes the week; it does the rest.

**Live:** https://hearth.cdantonio-portfolio.workers.dev

## What's in it

- **Welcome**: three quick questions (who you cook for, which meals, which nights are busy). Everything else Grandma learns by chatting.
- **Home**: today's meals, the week at a glance, suggestions waiting for your OK, budget and use-soon items.
- **Plan**: this week and next, with swaps and add-a-meal; next week stays a draft until you approve it.
- **List**: the grocery list built from the plan, with coupons to clip and your own extra items.
- **Kitchen**: what's at home (use-soon first), this week's deals, and your household settings.
- **Recipe**: why it was picked, what's at home vs. missing, and the steps.
- **Chat**: opens over any page (or click Grandma). It learns your likes, avoids, weeknight time and budget, and replies with actions you can apply.
- **Grandma**: the character who wanders the page, blinks, turns toward where she's walking, and opens the chat when clicked.
- **Google Calendar** (optional): reads free/busy only, so busy evenings get quicker dinners.

## Run it locally

```bash
npm install
npm run dev     # http://localhost:5173
npm run build
```

For the AI chat, create `.env.local` (git ignores it) with:

```
OPENAI_API_KEY=sk-...
OPENAI_MODEL=gpt-6.2-sol   # optional
OPENAI_REASONING_EFFORT=low   # optional: low, medium, high, xhigh
```

Without a key the chat falls back to simple built-in replies. For Google Calendar, add `VITE_GOOGLE_CLIENT_ID=...` (an OAuth client ID with the site's address as an authorised origin); without it the app offers a sample calendar.

## How it's built

- React, Vite, TypeScript and react-router. Mock recipes, pantry and deals in `src/data/mock.ts`.
- Shared state in `src/state/store.tsx`, saved in the browser's localStorage.
- Hosted on Cloudflare as one Worker (`cloudflare.config.ts`): the built site is served as static files, and `worker/index.ts` handles `/api/chat`, which forwards to OpenAI (model `gpt-6.2-sol`, set in `cloudflare.config.ts`) with the key kept as a Cloudflare secret. It uses the Responses API, because current models only take tools there, and translates to and from the simpler message format the app sends. `npm run dev` runs the same Worker locally.
- Pushing to `main` deploys through `.github/workflows/deploy.yml`. It needs the repo secrets `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID` and the variable `SITE_URL`. The old GitHub Pages address only forwards to the live site.
- The app was called Agent Grandma until December 2026. The old address, agent-grandma.cdantonio-portfolio.workers.dev, is now a tiny separate Worker in `legacy-redirect/` that sends visitors to the same page on the new address. Deploy it by hand from that folder with `npm install && npx cf deploy`; the workflow leaves it alone.
- Designs and flows live in Figma: https://www.figma.com/design/s4SQwqApXLH2csYyEfSJtm
