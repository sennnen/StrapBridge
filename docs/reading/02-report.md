# Reader 02: presenting data well (71 logged; 19 fetches failed or rejected)

Log: 02-log.jsonl. Short of nothing on count, but Datawrapper (~19 pages) and Wilke (15) exceed the 8-per-site norm because my subject names them. Search budget ran out at ~64 articles, so some named voices (Cairo, Kirk, OWID, Pudding, FlowingData, Observable) are thin or missing. Short Few PDFs and Heer/Bostock PDF were unreadable.

## 1. Rules (E = evidence, P = practice)
1. **Each card's first line is a finding in plain words, with qualifiers (period, unit) smaller beneath.** P. datawrapper.de/blog/text-in-data-visualizations; urbaninstitute.github.io/graphics-styleguide; analysisfunction.civilservice.gov.uk/policy-store/data-visualisation-charts; clauswilke.com/dataviz/figure-titles-captions.html
2. **One chart, one point; one highlight plus a one-sentence conclusion.** E: focused graphs got far more correct takeaways than merely decluttered ones (24 people, small). nightingaledvs.com/the-declutter-and-focus-concepts-...; storytellingwithdata.com/blog/2022/2/1/swdchallenge-declutter-and-focus; service-manual.ons.gov.uk/.../principles
3. **Grey/dim everything, then colour only what is off.** At most one or two highlights. P. datawrapper.de/blog/emphasize-with-color-in-data-visualizations/; clauswilke.com/dataviz/color-basics.html; storytellingwithdata.com/blog/two-tips-for-better-graphs
4. **No legends: label stages, series and bands where they sit.** P. clauswilke.com/dataviz/redundant-coding.html; urbaninstitute...; datawrapper.de/blog/color-keys-for-data-visualizations
5. **A trend line needs three things: a labelled "usual" band, the latest value tied to the big number by a dot, and the end values.** P. edwardtufte.com/notebook/sparkline-theory-and-practice-edward-tufte/; edwardtufte.com/?p=299; perceptualedge.com/blog/?p=160
6. **Bars start at zero; anything else (HRV, resting HR, skin temp) is a line or dot.** E/P. clauswilke.com/dataviz/proportional-ink.html; clauswilke.com/dataviz/visualizing-amounts.html; datawrapper.de/blog/line-charts. No area fill under a non-zero line.
7. **Sparklines in rows share one range, or each shows first and last values.** P. datawrapper.de/blog/weekly-chart-nintendo-console-sales-as-sparklines/; datawrapper.de/blog/guide-what-to-consider-when-creating-tables
8. **Repeated cards use the same x positions, ranges and order.** P. clauswilke.com/dataviz/multi-panel-figures.html; datawrapper.de/blog/what-to-consider-when-creating-small-multiple-line-charts; policyviz.com/2016/07/21/strategies-presenting-data-graphs/
9. **State what a range is (spread of your own nights, over what window).** E/P. clauswilke.com/dataviz/visualizing-uncertainty.html; nightingaledvs.com/unfair-comparisons-...; datawrapper.de/blog/confidence-intervals-value-markers-bar-charts
10. **Say each unit once per chart; sentence case; round numbers; no decimals that carry no meaning.** P. urbaninstitute...; datawrapper.de/blog/text-in-data-visualizations
11. **Chart ink on a coloured field: two text/ink levels, contrast at least 4.5:1 for text and 3:1 for marks, tinted not neutral.** P. datawrapper.de/blog/colors-for-data-vis-style-guides; datawrapper.de/blog/beautifulcolors; urbaninstitute...
12. **Never rely on colour alone; red/green or red/blue pairs fail.** E/P. clauswilke.com/dataviz/color-pitfalls.html; datawrapper.de/blog/fix-my-chart-donuts-into-bars
13. **Familiar forms only (line, bar, dot, band, calendar strip); a stranger must read it unaided.** P. nightingaledvs.com/step-9-...; service-manual.ons.gov.uk/.../choosing-a-chart-type; WWDC22 110342
14. **Order by importance; max ~4 lines per chart; if more, small multiples; fewer panels than you planned.** P. analysisfunction...; datawrapper small-multiples; nightingaledvs.com/adapting-dasboards-...; nightingaledvs.com/dashboards-human-brain-processing/
15. **Macro, medium, micro: summary sentence, then subset, then the one standout night.** P. developer.apple.com/videos/play/wwdc2022-110342
16. **Remove frames, minor gridlines and per-point markers, but keep one reference line or the line floats.** P. clauswilke.com/dataviz/balance-data-context.html; storytellingwithdata.com/blog/2019/9/19/strip-away-nonessential
17. **Each card must survive a screenshot with no explanation.** P. nightingaledvs.com/fourth-wave-a-changing-world/; analysisfunction...testing-dashboards
18. **Axis aspect ratio sets perceived drama: tall exaggerates change; keep slopes near 45°.** P. clauswilke.com/dataviz/coordinate-systems-axes.html; edwardtufte.com/?p=299

## 2. Disagreements
- **Declutter vs focus.** The one controlled study says decluttering mostly buys perceived professionalism; focus buys comprehension. Fit: do both, but spend effort on focus.
- **Dense vs simple.** Few says dense monitoring displays are fine if purposeful and used daily (perceptualedge.com/blog/?p=1374, ?p=832). ONS, SWD, Wilke say simplify first. Fit: Today is a daily monitoring page, so consistent rows are right, but only one thing may shout.
- **Minimal chrome vs context.** Wilke warns minimalism can leave floating marks. Fit: keep exactly one reference (usual band).
- **Memorability vs clarity.** Borkin: unusual forms are remembered, but not necessarily understood (World Bank summary). Fit: clarity wins.

## 3. Current pages against the rules (worst first)
1. **Trends cards (all):** wide tinted band with a bare line, no labelled meaning; "Usual 53–66" sits top right, far from the band; y ticks at the far edge (rules 5, 9, 16). Recovery strip's High/Normal/Low rows read as noise.
2. **Today, top card:** three tiny metrics each with a different invisible scale ("Today 56–153", "Usual 53–65") and a dot-on-slider whose meaning isn't stated (7, 9).
3. **Today and Sleep: sleep-stage chart** uses a four-colour legend above a pink/red/blue step plot on red; pink-on-red has weak contrast and blue-vs-red will fail some eyes (11, 12, 4).
4. **Effort chart:** purple filled area under a line with an unexplained moon and runner marker, no unit, no "usual" line; area fill without zero baseline (6, 16, 3).
5. **Detail rows (HRV, RHR, Breathing, Skin temp):** four near-identical slider rows, all equal weight, each with its own range text (2, 14).
6. **Every chart:** equal visual weight; nothing is dimmed, nothing is the point (3). Titles like "Sleep", "Active minutes" are labels, not findings (1).
7. **Nights/Workouts lists:** tab bar overlaps the last rows; two-column rows with no inline signal (17, 14).

## 4. Patterns to borrow the idea of
- **Typographic sparkline row:** number, then a short wide line with the usual band shaded, latest-value dot, end labels (Tufte notebook; Datawrapper tables).
- **Dot-on-range strip instead of paired bars** for "last night vs usual": one dot, one labelled band (Schwabish five charts; Few bullet graph critique).
- **Macro/medium/micro stack:** headline sentence, usual-vs-last-night strip, then one called-out night (WWDC22 110342).
- **Calendar heat strip for 30 nights of recovery,** muted, only the current night saturated (FT Visual Vocabulary; GOV.UK data principles).
- **Grey-all-then-recolour:** history in dim tint, tonight white and large (Datawrapper emphasize-with-color).
