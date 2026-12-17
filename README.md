# Kitchenfolk (formerly Hearth)

A meal-planning app with a kitchen agent, Grandma, who plans your meals every day and every week, writes the grocery list and finds the deals. You approve anything that spends money or changes the week; it does the rest.

**Live:** https://hearth.cdantonio-portfolio.workers.dev

## Ownership and license

© 2026 Christopher D’Antonio. Kitchenfolk and the original project materials I created—including its product design, original source code, writing, artwork, and branding—are my intellectual property. This repository is proprietary; see [LICENSE](LICENSE). No license is granted to reuse, modify, or redistribute those original materials without my written permission.

Third-party software, sample photography, and other externally sourced materials are excluded from this claim and remain subject to their own licenses and attribution requirements. See the package manifests and `ios/PHOTO_CREDITS.md` for relevant notices. Copyright is claimed only in material I own and to the extent it is protectable under applicable law.

## What's in it

- **Welcome**: three quick questions (who you cook for, which meals, which nights are busy). Everything else Grandma learns by chatting.
- **Home**: today's meals, the week at a glance, suggestions waiting for your OK, budget and use-soon items.
- **Plan**: this week and next, with swaps and add-a-meal; next week stays a draft until you approve it.
- **List**: the grocery list built from the plan, with coupons to clip and your own extra items.
- **Kitchen**: what's at home (use-soon first), this week's deals, and your household settings.
- **Recipe**: why it was picked, what's at home vs. missing, and the steps.
- **Chat**: opens over any page (or click Grandma). It learns your likes, avoids, weeknight time and budget, and replies with actions you can apply.
- **Grandma**: the character who wanders the page, blinks, turns toward where she's walking, and opens the chat when clicked.
- **Google Calendar** (optional): reads your events read-only, so busy days get quicker meals, meals out are left off the plan, and Grandma plans around what's on.

## Kitchenfolk for iPhone (in progress)

Kitchenfolk is the native SwiftUI iPhone app in `ios/`, formerly named Hearth. The website stays live for now because its Worker also serves Grandma's chat.

- Open `ios/Kitchenfolk.xcodeproj` in Xcode 26 and run the `Kitchenfolk` scheme on an iPhone simulator. It targets iOS 18 and up, iPhone only.
- `ios/Hearth/DesignSystem/` holds the colours (built from Grandma's indigo and magenta), type (SF Pro only) and soft surfaces. `Components/` holds the kit: buttons, chips, cards, recipe photos, Grandma's achievement stickers and their burst, the week strip, grocery rows and chat bubbles. Your kitchen holds a sticker book of 14 stickers earned from what the household does; up to five are shown off around the household avatar. `Grandma/` draws her natively from the same artwork as the web version.
- The app centres on meal planning with Grandma and a digital pantry that tracks what's at home and what to use soon. The web app's planning logic is ported to Swift in `Model/` and `Logic/`, and the app saves its state on the phone. It starts as a blank household with onboarding, which saves your answers as you go; debug builds have a developer Reset to start over from the first question.
- First launch asks a few quick questions (who's eating, kids, picky eaters and allergies, any diet, which meals including snacks, busy days (or your calendar), your weekly budget, what's already in your cupboard (with a search), and where you shop, since Grandma needs your stores to clip coupons); allergies are never planned. Then Grandma gives a short tour of each tab. If you skipped stores, the top of the List asks: share your location once or type an address and Apple Maps finds real nearby grocery stores (only selected store names and addresses are saved; pick one or several. Current coupon offers are sample data mapped to those stores, not live retailer offers. With several, the List groups items by the store to buy them at). Your kitchen → Change answers reopens the questions on one quiz-style page with a custom budget field (plus a diet: vegetarian, pescatarian or vegan, kept as strictly as allergies), and you can also just tell Grandma. Changes redraft next week; if this week no longer fits, Today asks before changing it. Grandma plans close to your budget and says how far over or under a week comes. On busy days breakfast and lunch are quick or made ahead and dinner is quick or a batch dish to warm up, and Today says what to prep tonight (overnight oats) or at the weekend. Next week is drafted to differ from this one, recipe amounts are scaled to how many you cook for, and stores that don't run coupons (Trader Joe's, Aldi, Costco and the like) never get coupons. Sample recipes come with Creative Commons photos, credited in `ios/PHOTO_CREDITS.md` and in the app. Tabs: Today, Plan (this week and next, swap or add meals, approve next week), List (groceries slide left and fly into a floating basket that gently shakes on arrival. Tap the basket to see its contents; a sale item's coupon sits underneath and clips itself when you tick it, with a little "You saved" celebration; swipe an item left to see which meals need it and ask Grandma for a substitute, and once you agree on one the recipe itself changes to use it (name, ingredients and steps), so the old item leaves the list and the substitute is either at home or on the list; ticked items wait in the basket until you tap "I've paid for these", which moves them into the pantry and counts the spend toward your budget; add your own items from the search pinned at the top, which suggests groceries as you type and forgives typos, and Grandma estimates their prices and looks for coupons too (coupons only come once you've picked a store); your own items) and Pantry (soonest to spoil first, add items, used up; no coupons). Recipes show why Grandma picked them, what's missing, the steps, and take your own photo. Grandma sits at the end of the tab bar; tapping her opens chat, where you can type or tap the mic and talk (the app asks for microphone and speech recognition permission the first time). Reply chips under the chat always answer what she just asked. Each page has its own chat: opening Grandma from a different page (or a different grocery or pantry item) starts fresh, with a hello and chips for that page. Her chat uses the live Worker's `/api/chat` and falls back to built-in rules offline. The OpenAI key never goes in the app.
- Your kitchen has Grandma's stickers: a themed sheet every month (past months stay in the book, showing what you earned), a lifetime sticker book, and points that unlock Grandma's secret recipes.
- Onboarding's busy-days page and Plan can read your Google Calendar events (titles, times, places and descriptions, read-only). Plan shows each event on its day, and tapping one shows the event and its current effect on the plan: busy days get quick or made-ahead meals, a dinner or lunch out is left off the plan and the list, a potluck gets a dish to bring, and Grandma's chat sees your events so she can plan around them. Events are kept on the phone and only leave it inside chat requests. The iOS OAuth client is set up in the Google Cloud project's Google Auth Platform (Clients → iOS, bundle ID `com.yogeandblub.hearth`, Calendar API enabled, scope `calendar.events.readonly` under Data Access) and its client ID is in `GoogleConfig.clientID` in `ios/Hearth/Logic/GoogleCalendar.swift`. While the app is in Testing, only accounts listed under Audience → Test users can connect, and Google signs them out after 7 days (Kitchenfolk then offers Connect again); publishing the app removes both limits. A sample calendar is always on offer.
- Debug builds include a Kit screen with every component for design review (launch with `-tab kit`). The same kit is on the "iOS kit" page of the Figma file, with colour variables in light and dark.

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
