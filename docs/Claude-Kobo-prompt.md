# Claude prompt for a Kobo edition

Paste the prompt below with the article or its HTML export. Keep the original and the Kobo edition as separate files.

---

Create a second, standalone HTML artifact for a Kobo Libra Colour running KOBrowser (Chromium). Keep my original artifact unchanged. Name the new file with a -Kobo.html suffix. Return the complete HTML file.

## Preserve the visual argument

Study the original before editing. Keep the section order, key comparisons, diagram geometry, caption placement, typography hierarchy, and the relationship between the text and each visual. Preserve the original claims, examples, calculations, links and attribution. Keep the original's distinctive shapes, accent colours, spacing rhythm and visual emphasis where they remain legible on E Ink. Use a light paper background and dark ink for body copy. Convert dark panels individually and check their text and strokes for contrast.

Preserve meaningful side-by-side comparisons whenever they fit. At narrower widths stack paired items in the original reading order with explicit labels. Keep a diagram and its legend together. If a detailed diagram becomes too dense, give it an overview and a tap-to-enlarge view with an obvious return button. Keep code readable through wrapping or local scrolling. Avoid horizontal scrolling of the entire article.

## Design for the panel

- Target 632 × 840 CSS pixels in portrait and 840 × 632 in landscape. Allow for a toolbar and test at 632 × 795 as well. Use a responsive viewport and keep zoom available.
- Start with 20–22 CSS px for body text, 1.45–1.6 line height, 16–18 px for labels and a comfortable margin. Use local system fonts. Make touch targets at least 48 × 48 CSS px.
- Use dark lines at least 2 CSS px wide for important paths. Distinguish series with labels, line patterns and shapes as well as colour. Check the design in grayscale.
- Use semantic text, CSS and inline SVG. Preserve meaningful illustrations, legends, axis labels and arrows. Give each diagram a clear title and a short text explanation. Ensure that SVG labels do not overlap paths or other labels at the target widths.

## Keep the animation educational

Keep every original explanatory transition and make each stage intelligible as a still image. For example, a migration diagram should show which database receives writes, the direction of reads, the fallback path and the backfill stage. Keep the same diagram in place as the active paths change.

- Draw a useful first frame immediately. Start motion on tap. Provide Play, Pause, Previous, Next and Replay with a visible step counter. Reserve space for captions and controls so the page stays still while they change.
- Prefer discrete stages with 2–4 seconds to read each caption. When movement itself teaches a concept, use a short sequence of 2–4 distinct positions per second in a small region. Leave the last frame visible. Avoid infinite loops, fading text, blinking, moving backgrounds and scroll-driven animation.
- Update only the elements that change. Pause playback when a diagram leaves the viewport, the page becomes hidden, or another diagram starts. Cancel old timers on restart. Respect reduced motion and allow manual stepping throughout.
- Preserve working calculators, quizzes, tables, answer reveals and navigation. Use normal document scrolling, tap controls and anchor links. Keep Page Up and Page Down available for the physical buttons. Avoid hover-only interactions and nested scrolling areas.

## Deliver and check

Make the file work offline when opened locally. Inline the CSS, JavaScript, SVG and any required assets. Use plain JavaScript, no external libraries, remote fonts, analytics, account sign-in or network calls. Retain external references as ordinary links. Avoid WebGL and video. Provide useful static content if a script fails.

Before returning the file, check portrait and landscape, initial and final frames, repeated Play and Pause, manual stepping, anchor links, scrolling and calculator results. Verify that reading order, facts and diagram relationships still match the original. Report any compromises in a short note outside the artifact. Clearly distinguish checks you ran from checks that still require a physical Kobo.
