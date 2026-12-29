---
description: Accessibility rules (WCAG 2.1 AA) for UI source files
paths:
  - "**/*.html"
  - "**/*.css"
  - "**/*.scss"
  - "**/*.jsx"
  - "**/*.tsx"
  - "**/*.vue"
  - "**/*.svelte"
---

# Accessibility — WCAG 2.1 AA is the minimum

- **Semantic elements for interactive controls:** `<button>` for actions, `<a href>` for navigation,
  native form controls — never a clickable `<div>`/`<span>`. Native elements bring keyboard and
  screen-reader support for free.
- **Visible focus:** never remove `:focus`/`:focus-visible` outlines without an equally visible
  replacement. Keyboard users navigate by it.
- **Keyboard operable:** everything reachable and usable with Tab, Shift+Tab, Enter, Space, Escape and
  arrow keys where expected; logical tab order; no keyboard traps; dialogs trap focus while open and
  return it on close.
- **Labels:** every input has a programmatic label (`<label for>`, or `aria-label`/`aria-labelledby`);
  icon-only buttons have an accessible name. Placeholder text is not a label.
- **Errors:** form errors are announced (`aria-live` or `aria-describedby`) and say how to fix them.
- **Contrast:** 4.5:1 for normal text, 3:1 for large text, UI components, focus indicators and
  meaningful graphics — in every theme, including dark mode.
- **Not by colour alone:** status, errors and chart series also use text, an icon or a pattern.
- **Alt text:** informative images get a concise `alt`; decorative ones `alt=""`.
- **Reduced motion:** honour `prefers-reduced-motion`; no auto-playing or flashing animation.
- **Target size:** pointer targets at least 24×24 CSS px (44×44 for primary touch targets), with spacing.
- **Structure:** one `<h1>` per page, headings in order, landmarks (`<main>`, `<nav>`), `lang` set.
- **ARIA last:** prefer native semantics; ARIA that contradicts the element is worse than none.
- **Zoom/reflow:** usable at 200% zoom and 320 px width without horizontal scrolling.
- **Evidence:** a frontend PR states how each of these was checked. The same floor applies to mockups.
