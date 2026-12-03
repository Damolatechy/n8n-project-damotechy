# DESIGN.md — Demo Restaurant Brand

## Brand feel
Calm, warm, and generous. The page should feel like a welcome, not a dashboard. Soft motion, clear hierarchy, and plenty of breathing room. Avoid generic admin templates, default AI layouts, and interchangeable SaaS card grids.

## Color tokens
- Background (paper): `#f6efe3`
- Ink (text): `#1f1a17`
- Muted text: `#6f655c`
- Accent (terracotta): `#b4482c`
- Accent ink: `#ffffff`
- Line / border: `#dccfbb`
- Card surface: `#fffaf1`
- Success: `#2f6b4f`
- Error: `#a3281d`

## Typography
- Headings: **Fraunces** (serif), weights 500/700, optical sizing enabled.
- Body: **DM Sans** (sans-serif), weights 400/500/600.
- Use one serif and one sans family. Make their roles clearly distinct.
- Default body size 16px, line height ~1.45–1.5.
- Prefer generous line lengths under 80 characters.

## Spacing and layout
- Mobile-first, single-column primary flow.
- Generous vertical rhythm; avoid dense grids.
- Rounded corners (12–18px) for surfaces and inputs.
- One memorable element per screen; keep everything else quiet and disciplined.

## Motion
- Soft, purposeful motion only.
- One orchestrated entrance sequence per page load is preferred over scattered micro-animations.
- Respect `prefers-reduced-motion`.
- Motion should answer a user action or reveal what changed.

## Avoid
- Default AI aesthetic (cream + high-contrast serif + terracotta as a tell).
- Numbered markers unless content is truly a sequence.
- Identical rounded cards with the same shadow everywhere.
- All-caps labels, unnecessary typographic labels, and template chrome.