# Reader 09 report: Cairo, Kirk, OWID, Pudding, Observable, FT/BBC/Economist, Butterick, Kennedy, Lupi, Evergreen

41 articles logged in 09-log.jsonl. About 22 fetches failed or were unusable (403/429, binary PDFs, empty shells) and are not logged. Two dups with other readers were dropped. Not reached: Kirk's own site (his SAGE posts 403), Observable (429), FlowingData (403), BBC cookbook (empty), Medium (Jeremy Thorp, Google), Meeks (403), Marcotte/Keith primary essays. Slip to disclose: I opened one datawrapper.de page (Amanda Cox talk) and one nightingaledvs.com page (Lupi interview) before noticing they were off-limits. I did not log them or use them below.

## 1. Strongest rules
1. Title is the takeaway, written as a sentence with a verb. Readers look at the title first, then axes, then data. [practice] imedd Burn-Murdoch; policyviz annotate; Economist lessons.
2. Add annotation in words. In a four-version test, bare charts ranked lowest and a titled, annotated chart highest. Point at the pattern, not at the existence of data. [practice, one small test] imedd; simplystatistics Cox.
3. Mute everything except what matters: grey series, one coloured highlight; same colour always means the same thing. [practice] imedd; datajournalism unspoken rules; Economist lessons; Butterick color.
4. Give every number a comparison. A bare big number only works for people who already know last week and the target. [practice] Evergreen fourth-purpose; ILO.
5. Direct-label instead of legends; label only the key items. [practice] datajournalism; policyviz; imedd.
6. Bars start at zero. Line charts need not, so pick a scale that shows movement without exaggerating. [practice] onlinejournalismblog; datajournalism.
7. One or two metrics per page with a short note beside them. Cram-everything pages hide caveats. [practice] Evergreen problem-with-dashboards, webpage; ILO.
8. Overview first, zoom and filter, details on demand. Definitions and method go last. [practice] OWID two-columns (Shneiderman).
9. Make meaningful differences obvious; subtle ones read as errors. Most important thing is the most noticeable. [practice] ProPublica; Kennedy part 2.
10. Few type sizes with small steps; vary weight and colour more than size. iOS ladder: 34, 17, 15, 13, 11 minimum. At most 2-3 heading levels, no underline. [practice] Kennedy iOS 26; Butterick headings, point-size.
11. Emphasis has one device. Bold or italic, never both. Uppercase needs 5-12% tracking and should be under one line. [practice] Butterick bold-or-italic, letterspacing, small-caps.
12. Whitespace is the default grouping tool. Gap about half to one line between related items, more between groups. Remove table and card borders first, add back only where they help. [practice] Kennedy part 1; Butterick tables, space-between-paragraphs; ProPublica proximity.
13. On dark grounds, containers must recede. Bright containers draw the eye first. Dividers stay quiet. Squint test. [practice] Kennedy dark-interfaces.
14. White text over a busy or bright image needs a scrim (about 35% dark overlay) or gradient. Body contrast at least 4.5:1, large text 3:1. [practice; WCAG numbers] Kennedy part 2, 100-things.
15. Liquid Glass on the navigation layer only; content layers stay plain. [practice] Kennedy iOS 26.
16. Show limits. Precision implies confidence the data lacks; round, say what was left out, and give a key for any non-standard glyph. [practice] Utah dashboards; Lupi (both pages).
17. Each screen answers one named question; without it you get unconnected charts. Stacked sections with one chart per point work on mobile. [practice] Pudding x2.
18. Centre only short lines; left-align explanations. [practice] Butterick centered-text; Kennedy 100-things.
19. Right-align comparable numbers only. [practice] Kennedy 100-things.

## 2. Where good sources disagree
- Simplify vs complexity. Lupi and Cairo (reading-as-text) defend dense, layered work given an entry point; Butterick/Evergreen/Pudding say one point per page. Fits us: simple on Today, depth one tap down, with clear entry points. Lupi's "dense is fine" does not excuse dense screens with no hierarchy.
- Annotations vs minimalism. The FT test favours more words; Tufte-style stripping favours fewer. Fits us: one sentence-level annotation per chart, nothing else.
- Zero baseline. Strict for bars, optional for lines. Fits: recovery/HRV trends can use tight ranges; effort bars start at zero.
- Rules vs goals. Muth says all rules are conditional on the chart's goal. Fits: state the goal per screen first.
- Big-number cards. Evergreen warns against them for general audiences; they are fine only with a comparison.

## 3. What is wrong with the current pages (judged from these rules; I did not re-inspect the screenshots in detail)
1. Bare yet dense: likely many equal-weight numbers with no title sentence or annotation (rules 1, 2, 7).
2. Bare numbers without usual range or comparison on Today and Details (rule 4).
3. Containers or dividers that compete with content on the red ground (rules 12, 13).
4. Too many type sizes or uppercase untracked labels (rules 10, 11).
5. Trend charts without direct labels or a highlighted point (rules 3, 5).
6. HRV and sleep stages shown as exact with no honest hedge (rule 16).

## 4. Patterns worth borrowing the idea of
- Shneiderman page shape: top summary sentence, charts below, definitions last (OWID two-columns).
- Grey context lines with one coloured line plus a reference benchmark (usual range band) with a verbal annotation (imedd Burn-Murdoch).
- Dashboard report: one or two metrics with a short side note (Evergreen problem-with-dashboards).
- Chart controls that change with the active view (OWID redesign), applied to the range selector.
- Scrim plus quiet containers for text on flowing colour (Kennedy dark-interfaces, part 2).
