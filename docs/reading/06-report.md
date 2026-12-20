# Reader 06: typography, numerals, colour (70 logged)

E = evidence (study or data), P = practice (expert opinion). Names refer to titles/sites in 06-log.jsonl.

## Rules
1. **Few sizes, clear steps.** System text styles only, at most five per page (hero word, big number, row title/value, secondary, footnote). Scale first, weight second; two or three styles are usually enough. No two styles within about 2pt. P. Apple typography.md; WWDC22 110381; Butterick point-size.
2. **Nothing lighter than Regular; small text on dark steps up a weight.** Heavier weight also buys contrast (APCA wiki: about Lc 15 is a 400 to 700 step). P/E. Apple typography.md; W3C APCA wiki; Material codelab; PMC5213401 (light-on-dark was read about 40% more slowly).
3. **Bigger can be lighter, smaller heavier.** SF Text for 19pt and under, Display from 20pt; never scale Text up. P. Jim Nielsen (WWDC notes).
4. **Width is one move.** Use `.fontWidth` on the hero word or one big number only, never labels. P. WWDC22 110381; Blake Crosley; A List Apart variable fonts.
5. **Stacked or live numbers are tabular.** Live heart rate, durations, list values; proportional only inside sentences. P. Butterick alt-figures; Type Network; Jim Nielsen; Salminen; MyFonts figures.
6. **Values right-aligned, labels left, one precision and one duration format.** Units small but not thin. P. ALA tables; Uxcel; Microsoft figures.
7. **Contrast floors.** Text 4.5:1, large text and graphics 3:1, aim 7:1 for small text. No rounding. Measure at the lightest point of a gradient, with alpha applied. E. W3C 1.4.3/1.4.11/1.4.6; WebAIM; Apple dark-mode.md and accessibility.md.
8. **WCAG is the floor, APCA a second opinion.** WCAG over-rates dark pairs and ignores polarity. APCA (Lc 90 body ideal, 75 body minimum, 60 content, 45 headline, 30 absolute minimum) comes mostly from its authors; WCAG 3 has no date. E (contested). Datawrapper contrast; Myndex WhyAPCA and #30; W3C APCA wiki; Tuttle rebuttal (advocacy).
9. **Light-on-dark has a ceiling.** Pure white small text blooms. Off-white or about 90% for body, full white for the hero only; Lc cap about 90 for small dark-mode text. E/P. PMC5213401; Superhuman; Myndex #111; BC gov.
10. **Saturated colour on saturated ground vibrates.** Blue against red shimmers (similar brightness); saturated deep reds are risky for text whatever the ratio. E/P. MDN luminance; Purdue; BC gov; Datawrapper beautifulcolors.
11. **Colour one highlight.** Quiet everything, colour what matters; lower priority is the same hue less saturated, not a new hue; three or four hues at most. P. Datawrapper emphasize, fewer-colours, style guides.
12. **Magnitude is lightness of one hue; categories are few labelled hues.** Test in greyscale. E/P. ColorBrewer; Datawrapper which-scale and colourblind part 2.
13. **Never colour alone.** Add a word, shape or position. Red is danger in some cultures, luck in others; red as a ground cannot also be an alarm. P. Apple color.md and accessibility.md; Microsoft Surface; EU web guide.
14. **Text-bearing surfaces are controlled.** Glass belongs to navigation, not content cards; use thicker standard material for text; clear glass needs about 35% dimming; no resting overlaps; test Reduce Transparency and Increase Contrast, alone and together. P. Apple materials.md, WWDC25 219; Infinum (one beta measurement, 1.5:1); Pimp My Type.
15. **Non-data ink in steps.** Gridlines faintest, axis labels mid, titles darkest; no boxes in boxes. Sparklines frameless, one colour, end-point labelled, a shaded normal band, no stoplight colours. P. ALA tables; Datawrapper style guides; Tufte sparklines.
16. **Leading and measure.** Body leading 120 to 145%; tight leading only on one-to-two-line rows; heavy faces need more. 45 to 90 characters per line. P. Butterick; Apple WWDC20 10175; MyFonts manual.
17. **Verdict, one line, few numbers.** Detail one tap down. Small multiples share template, axes and a reference line. P. Mobbin; Pew.
18. **Honour Dynamic Type to 200%**: stack at large sizes, don't scale every element. P. Apple accessibility.md; Blake Crosley.

## Disagreements
- **WCAG vs APCA:** fits here because all text is light on dark red. Use WCAG as pass/fail, APCA to choose size and weight of small labels.
- **Dark grounds for data:** Toptal and BC gov say poor for dense data; Apple allows dark-only for immersive. The ground is fixed, so the lesson is sparseness.
- **Legibility rules:** Emigre voices call them partly learned; studies disagree on typeface. Size, weight and contrast are the consistent factors.
- **Spell out vs abbreviate units:** SAP, New Relic and Apple Keynote differ; consistency matters most.

## Current pages, worst first
1. **Blue on red** in Sleep (Deep stage) and Effort (blue band, purple wash); light/REM/Awake are pink shades on dark red; legend squares tiny.
2. **Too many near-equal sizes** on Today's cards (11 to 17pt labels); "Usual 53–65" is the smallest, dimmest line yet carries the meaning.
3. **Trends charts:** seven cards, different forms and scales, tiny white-alpha ticks (5h, 60, 10,000), no common template.
4. **Tab bar over rows** on Nights, Workouts, Trends: row text collides with its labels at rest.
5. **Bare and dense:** big hero, then flat cards at one weight, no lead line per card, nothing highlighted.
6. **Units and formats:** "bpm", "ms", "breaths/min" thin and small; durations mix "7h 5m", "0:21–8:03", "42m".

## Ideas to borrow
- Verdict, context line, three tabular numbers (Mobbin; Tufte).
- Frameless sparkline with end label and a shaded "usual" band in place of slider tracks (Tufte sparklines).
- One small-multiple template for Trends: same height, axes, last point highlighted (Pew).
- A grey ladder in one tint for non-data ink (Datawrapper style guides).
- One width/weight contrast on the hero, system styles everywhere else (WWDC22).

## Shortfall
70 logged, none short. About 28 fetches failed or were rejected (403/404, unreadable PDFs, empty pages, weak or advocacy-only). The search budget ran out partway, so the last 20 articles came from URLs surfaced earlier. Four logged pages were removed to keep Apple and Datawrapper at 8 each.
