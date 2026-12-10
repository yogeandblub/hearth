# Reference: onlybags.biz motion and interaction

Captured 2026-12-09 with REA (headless Chrome, 1440x900, motion allowed) plus a read of the site's public CSS and JS.
Evidence: `ev_aca2ed2447348c77028be9d3afd842107a3eb0f45930d394894b1aa26ca7fbfd` (load + scroll) and a second run (cart click).

## Stack
Nuxt (Vue 2) + three.js (GLTF + Draco) + anime.js. One fixed full-screen `<canvas>` sits over the page for the 3D cart.

## Moving parts

| Part | What moves | How | Numbers |
|---|---|---|---|
| Product tiles | Each bag spins forever | Animated GIF turntable as a `background-image` (PNG fallback) | No JS; costs nothing at runtime |
| Tile hover / focus | Bag grows, tile tints, overlay button fades in | CSS `transform: scale()` + `transition` | Scale 1.6 to 1.8 (IKEA 1.4 to 1.6), `.25s`, tile bg `#f5f5f5`, overlay `opacity 0 to 1` |
| Links and buttons | Black fill, white text, underline | Instant colour invert, no transition | `--color-text` swaps with `--color-bg` |
| 3D cart (first-person, hands on handle) | Rises from below the fold when the page loads | three.js camera tween | First reveal waits 5 s, then 2000 ms `easeInOutCubic` |
| Cart click | Camera tilts down to look into the basket; page shows through | Click target, then a `zoom` camera state | 500 ms `easeInOutCubic`, camera position and X-rotation tweened together |
| Add to cart | Bag drops into a fixed slot in the basket, rotating to a set angle | anime.js on position.y + rotation | In 1500 ms `easeOutCubic`; out 500 ms `easeInCubic` (back up) |
| Cart drawer | Rows panel expands from the bottom bar | Collapsible + `scroll-behavior: smooth` | Max 40vh |
| Preloader | Red screen with marquee text rows running opposite ways | CSS `@keyframes translateX(0 to -100%)` | 5 s linear, infinite |

## Layout that makes the motion read
- Hard 1px black grid (12 columns): sticky header and fixed footer, both 40px. Tiles are 6 across on desktop, 4 on tablet and 2 on phone.
- Small uppercase labels with letter-spacing `.05em`, on white. Everything moving is product; the chrome holds still.
- Three camera states form a small state machine: `hidden` (route is not `/`), `normal` (peek) and `zoom` (cart open).

## Ideas for Agent Grandma (design choices, not observed)
- Meal art in tiles could turn or steam in a slow loop, like the bag turntables. Hover could scale the food with a .25s ease, and food is never tilted.
- A camera tween from peek to open (500ms ease-in-out) could carry the grocery basket or list, so items visibly drop in when added from a recipe ("Add missing to list"). That matches the drop-in at 1500ms easeOutCubic.
- Instant invert on nav and buttons is a cheap, confident hover. It would replace the current fades.
- Respect `prefers-reduced-motion`. onlybags doesn't check for it; we already do.
