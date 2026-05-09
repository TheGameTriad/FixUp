---
noteId: "c096cc30499c11f1980c05e8b47e98a1"
tags: []

---

# Product

## Register

product

## Users

**Clients** — homeowners and residents who need handyman work done. They use the app to post jobs, browse available professionals, track request status, and leave reviews. Context: mobile-first, low-frequency usage, moderate trust threshold — they need confidence before hiring a stranger.

**Handymen** — skilled tradespeople (electricians, plumbers, general contractors). They use the app to browse available jobs by location, accept work, manage their profile and reviews, and communicate with clients. Context: daily or near-daily usage, on-the-go, often on mobile between job sites.

**Admins** — internal operators managing the platform. They view and manage both client and handyman accounts. Context: desktop, operational, efficiency-focused.

## Product Purpose

FixUp connects clients with vetted local handymen. It exists to reduce the friction and anxiety of hiring tradespeople. Success looks like: a client posts a job and gets a reliable professional quickly, and a handyman fills their schedule with quality leads without wasted overhead.

## Brand Personality

Premium, polished, modern. Confident without being cold. The product should feel like it was built by people who take craft seriously — not a startup MVP, not a generic marketplace. The brand color (orange #FF6B1A) carries warmth and energy; the UI should let it breathe, not drown in it.

## Anti-references

- **Neon-on-black startup**: aggressive dark surfaces with glowing neon accents — looks cheap and untrustworthy for a service that requires handing a stranger your home address.
- **Generic SaaS cream**: overly corporate beige/white, Notion-clone aesthetics — too flat for a brand with real personality.
- **Cluttered marketplace**: dense, overwhelming layouts like early TaskRabbit or Craigslist.

## Design Principles

1. **Trust before delight** — every design decision should first ask "does this make users feel safe?" A polished dark mode builds credibility; flashy effects that distract from clarity do not.
2. **Orange earns its place** — the brand color is the single accent. It signals action, not decoration. Use it for interactive affordances and key status; keep surfaces neutral so the accent reads.
3. **Dual-context aware** — handymen use this on mobile between jobs; clients use it when stressed about a broken pipe. UI must work at arm's length, in sunlight, under pressure.
4. **Premium through restraint** — quality comes from whitespace, type hierarchy, and surface depth, not from added decoration. The dark mode should feel like a well-lit workshop, not a nightclub.
5. **Semantic color system** — every color value comes from a named token. No hardcoded hex in component logic. This lets the theme system work correctly and the brand evolve without a rewrite.

## Accessibility & Inclusion

- Target WCAG 2.1 AA minimum. Brand orange (#FF6B1A) on dark background (#08090F) achieves ~5.1:1 contrast ratio — acceptable for large text and UI components.
- Respect `prefers-reduced-motion` — already in globals.css, must be preserved.
- All interactive elements must have visible focus states.
- Theme toggle must be keyboard-accessible with ARIA labels.
