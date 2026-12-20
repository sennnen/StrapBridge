# Reader 03 report: dashboards, glanceable displays, small-screen data

71 articles logged in `03-log.jsonl`. Apple has 22 of them and NN/g 18, over the 8-per-site cap. Counting only 8 from each, 47 are within the cap. WebSearch ran out of its shared budget, so I could not widen the sources. Apple HIG pages were fetched as `.md`, which returns the real text. About 25 fetches failed or were rejected (403s, binary PDFs, abstract-only pages, and two Apple pages whose summary was generic).

## 1. Rules (E = evidence, P = practice)
Log URLs are shortened to the site and page.

1. **Hold the first screen to about 3 to 5 groups, 4 items max in any glance group.** (P) Apple widgets 2020 "max four pieces"; watch faces median 4 (arxiv 2310.16185); Tabular Editor "about five KPIs"; NN/g chunking 3 to 6 chunks.
2. **Lead with the answer, then the support, then detail; only two levels deep.** (P, one E) NN/g progressive-disclosure ("beyond 2 levels typically low usability"); uxtigers (IBM Training Wheels study); Oura blog and Instrument (three levels: glance, focus, explore).
3. **Sparse is as wrong as dense.** (P) HIG widgets.md: sparse feels pointless, dense is not glanceable. Fix by choosing the few essentials and a longer-look layer, not by adding or deleting wholesale.
4. **A number needs a baseline and a verdict beside it.** (P) Tabular Editor (value, gap, trend; colour the gap not the value); Smashing 2021; Few via Data School. Use "usual range" plus one word ("above usual"), not a slider.
5. **Every chart gets a one-sentence takeaway above it.** (P) WWDC22 110342, HIG charts, Amanda Cox (use a verb in the title).
6. **One chart, one question, one emphasised element.** (E) Kellogg/Franconeri: decluttering alone did not help comprehension; adding focus made viewers about 2.5x likelier to state the conclusion (24 participants). WWDC22 110340.
7. **Position and length for amounts; colour only flags.** (E, from Cleveland-McGill via NN/g dashboards-preattentive). Bars from zero for sums (steps, minutes); lines with a non-zero baseline for HRV, RHR, temperature (HIG charts).
8. **Prefer linear to radial on phones; default window is a week.** (E) Brehmer et al. 2018 (100 phone participants: radial slower and less preferred; sleep has a weekly cycle).
9. **Small preview charts have no axes or grid; the full chart has about four grid lines at familiar values.** (P, Apple) WWDC22 110340 and 110342; HIG charts.
10. **The preview and the detail chart share style, colour and marks.** (P, Apple) HIG charting-data (Health Trends is the example).
11. **Cards are for mixed, browsable content. Comparable things go in aligned rows.** (P) NN/g cards-component, data-tables; ui-patterns; Ramotion. Each card holds one concept.
12. **Boxes are a strong grouping signal, so only box a real group or a tappable thing.** (P) NN/g common-region; WWDC20 10171 (static facts sit on the background, only actionable things in containers); WWDC25 356 (hierarchy by layout, not extra backgrounds).
13. **Proximity before borders; section gaps must exceed item gaps.** (P) NN/g proximity, visual-hierarchy.
14. **At most 3 type sizes and 2 large elements; supporting text steps down by label level (primary, secondary, tertiary).** (P) NN/g visual-hierarchy; WWDC23 10138; HIG materials (avoid quaternary on thin materials).
15. **Contrast 4.5:1 up to 17 pt, 3:1 at 18 pt or bold; body no smaller than 11 pt on iOS.** (E, WCAG via HIG accessibility.md; typography.md).
16. **Chart touch: whole plot area is the hit target, scrub to read, readout in a fixed place.** (P) HIG charts; WWDC22 110340; Nieman/MobileVis. Marks about 2 mm wide are not targets (NN/g touch-target: 1 cm minimum).
17. **On a phone, cut: shorter range, fewer labels, coarser axis, no value labels.** (P) Adobe CHI 2020 case; Visual Cinnamon; HIG charts (short axis labels, units in the title).
18. **Slow metrics belong in the long-view tab, daily ones on Today.** (P) Oura blog.
19. **Glass and heavy effects stay out of the content layer.** (P) WWDC25 219, HIG materials.md.
20. **Never hide something the reader needs; label every drill-down specifically.** (P) uxtigers, NN/g information-scent.

## 2. Disagreements
- **More space vs fewer things.** NN/g "utilize screen space" says spend space and prefer density; Apple and Oura say reduce. Fits this app: Apple's "balance" rule. Fewer groups, but each filled enough to carry a number, a baseline and a verdict.
- **Cards.** NN/g and ui-patterns accept cards for dashboards. Ramotion, WDD and the NN/g tables article say comparable data goes in rows. Fits: one deliberate group per concept, rows for Nights/Workouts and for the four overnight vitals.
- **Small multiples vs overlay.** Datawrapper and ONS favour small multiples for shape; Metabase favours overlay for comparing periods. Fits: small preview per metric, one overlay (this week against usual band) in the expanded chart.
- **Decluttering.** Popular advice says it helps; Kellogg found no comprehension gain without focus.

## 3. What is wrong with the current pages (most serious first)
1. **Today, the three-tile row (Heart rate / HRV / Resting HR).** Each tile has value, slider, and range text at about 11 pt. Dense small print inside a box; sliders are not an established form. Breaks rules 1, 4, 14, 15.
2. **Today, bottom third empty while the top is tiny.** "Bare and dense" at once: space is unspent and nothing hints at more below. Rule 3, HIG scroll-views.
3. **Every block on every page is its own box.** Today's four cards, Details' three, Trends' nine: boxes say nothing, so groups are not legible. Rules 11, 12, 13.
4. **Trends, nine near-identical cards** with duplicated axis labels, a "Recovery" strip with 2 mm bars that look tappable, and the same weight for sleep and skin temperature. No hierarchy, long scroll. Rules 6, 9, 16.
5. **Charts with no takeaway sentence**, e.g. Effort chart "Harder day than usual" is a title, but the sleep stages and HRV lines have none. Rule 5.
6. **Details page, HRV / RHR / Breathing / Skin temp as slider rows with an ambiguous "Usual 53 to 65" under each.** Should be a table-like list with the value, a word ("above usual") and the range. Rules 4, 11.
7. **Footnote paragraphs** (stages estimate, WHO, thresholds) at small size on red. Contrast and rule 3.
8. **Nights and Workouts: last rows sit under the floating tab bar** (HIG tab-bars, scroll-views).
9. **Cryptic labels** ("Slowed by", "Energy, estimated"). Rule 20.

## 4. Ideas worth borrowing
- **Oura's three-level, time-horizon split** (Today, key vitals with baseline, long-term): ouraring blog, Instrument case study.
- **Preview platter to interactive chart to tappable summary rows (macro, medium, micro):** WWDC22 110342.
- **Sparkline as a word-sized graphic with a grey normal band and a dot tied to the current number:** Tufte.
- **Weather-style one-line chart headline above a chart:** HIG charting-data.
- **Large-text layout ("High") as the glance and Apple's six standard watch layouts:** WWDC23 10309.
