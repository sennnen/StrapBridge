# Reader 01: Apple platform design (71 articles logged)

Log: `/private/tmp/claude-501/s/643200816570/scratchpad/reading/01-log.jsonl`. Apple pages are at the 35 cap. Nine more Apple pages were read and then removed from the log to stay under it (Pickers, SF Symbols, Loading, Progress indicators, HealthKit, Activity rings, Sheets, Live Activities, Motion). Short URL names below, e.g. "HIG charts" = `developer.apple.com/tutorials/data/design/human-interface-guidelines/charts.json`.

## 1. Rules (E = evidence, P = practice)

1. **One chart answers one question, and says the answer in a sentence above it.** A chart is a strong signal, so only the most important data becomes one; lookup data goes in a list. Title, subtitle or total, not a bare label. (P) HIG charting-data, HIG charts, wwdc2022/110340, wwdc2022/110342.
2. **Show three levels: macro (average or total), mid (subset), single point.** Use tappable summary rows or press-and-drag to move between them. (P) HIG charting-data, wwdc2022/110342, wwdc2023/10037.
3. **A preview chart omits gridlines and labels. The expanded chart keeps the same shape, colours and numbers.** Detail charts use about four horizontal gridlines and familiar steps (0, 20, 40; 7-day strides). (P) wwdc2022/110340, wwdc2022/110342, HIG charts.
4. **Use the mark that fits the data.** Bars for sums per day, with a zero baseline. Lines for physiology; a non-zero baseline is fine. Bars keep gaps visible. (P) HIG charts, wwdc2022/110340.
5. **Put one band for "usual" behind a line, label it once, and keep the y-domain fixed.** Use a RuleMark or Rectangle/AreaMark, translucent. Don't repeat "Usual a–b" under every metric. (P) wwdc2022/10137, kodeco, antongubarenko, altini resting-physiology.
6. **Judge against the person's own history. Never score "higher is better".** Stable below range is not good, and a spike above range is not a reward. (P) altini stability, altini resting-physiology, altini dashboard.
7. **Trend windows need at least 30 days, with a 7-day smoothed line.** Show today's value separately from the trend. (P) altini long-term-trends, wwdc2023/10037.
8. **Colour never carries meaning alone.** Add text, position or shape, and separate adjacent colour segments. (E: WCAG; P: Apple) HIG color, HIG charts, widgets, wwdc2022/110340.
9. **Contrast numbers are checkable.** Text needs 4.5:1, or 3:1 at 18pt or bold. Chart lines, bars and range tracks need 3:1 against what is directly behind them. Test the worst region of a gradient. Aim for 7:1 on small custom text. (E) WCAG contrast-minimum, WCAG non-text-contrast, HIG dark-mode, HIG accessibility.
10. **Glass is for the control layer only. Brand colour goes in the content layer.** No glass on glass, and no glass in list rows or cards. Regular variant, not Clear. (P) wwdc2025/219, HIG materials, HIG branding, meet-with-apple/208, createwithswift.
11. **Translucency costs legibility, and Apple walked it back.** Beta 3 made bars more opaque. Measured contrast was as low as 1.5:1 in places. Test with Reduce Transparency and Increase Contrast on. (E: infinum; P: others) infinum, macrumors beta-3, nngroup, pimpmytype, acorn.
12. **Hierarchy comes from layout and grouping, not extra borders or backgrounds.** One visual anchor per screen, larger or higher contrast. Group with space, separators or a container shape, not all three. (P) wwdc2025/356, wwdc2025/359, HIG layout.
13. **Widgets are balanced when neither sparse nor dense.** Sparse feels pointless. If a layout is too dense, move to a larger size or swap text for graphics. Show only what ties to the main purpose. (P) HIG widgets, wwdc2024/10098.
14. **Progressive disclosure has at most two levels.** Frequent things first, a labelled path to the rest, one disclosure control per view. Health's own pattern: a few Highlights, then "Show All". (P; some evidence) nngroup progressive-disclosure, HIG disclosure-controls, macstories health-ios13, wwdc2022/110342.
15. **Type: 17pt body, 11pt floor, no thin weights, text styles for hierarchy, layouts that stack at large sizes.** Hierarchy uses the four label levels (label, secondary, tertiary, quaternary), not made-up greys. Controls are 44pt. (P) HIG typography, HIG labels, HIG accessibility, HIG buttons.
16. **Tab bar: navigation only, always visible or minimised on scroll, filled symbols, monochrome or a clearly contrasting accent.** Selection must not be red on red. (P) HIG tab-bars, wwdc2025/323, pimpmytype, nngroup.
17. **Mobile health users complain about too much data and overlapping text first.** 75% prefer text with charts to charts alone. Annotate what counts as normal. (E) ar5iv 2209.00838, arxiv 2604.24448.
18. **Always show freshness.** "Updated Xs ago", with value changes animated over 200–400 ms. (P) smashing real-time dashboards, HIG progress (cut from log).

## 2. Where sources disagree

- **Glass or opaque:** Apple's sessions say use glass for navigation and let content show through. NN/g, Tsai's roundup, pimpmytype and Infinum say text on translucency fails. Apple's own beta 3 sided with opacity. For this app: glass only on the tab bar and back button, and solid or thick surfaces under all text.
- **Single score or parts:** Altini argues combined scores hide what changed and reward the wrong signal. Competing apps lead with one. Our fixed choice (words, no score) fits Altini. Show two or three contributing metrics as change versus usual.
- **Zero baseline:** HIG says bars from zero, but lines (heart rate) need not start at zero. Both are consistent when each chart follows its mark type.
- **Low HRV variability:** researchers differ on whether low spread is good coping or a risk (Altini notes both). Don't interpret it with a rule.

## 3. What is wrong with the current pages (worst first)

1. **Trends page: eight near-identical cards, each with its own title, "Average", a big number, a "Usual" range, axis labels and two label columns.** This is the "dense" complaint. It breaks rules 1, 3, 5 and 17 (one question per chart, band labelled once, take-away sentence missing).
2. **Red on red.** Light-sleep and active-minutes bars are red on a red card, and the sleep-stage chart relies on four colours, one of them red, with only a legend for meaning. Selected tab, back buttons and the recovery-day dots are all red-on-red too. Breaks rules 8, 9, 16.
3. **Every card is a translucent dark-red panel over a moving red ground.** That is content-layer glass, with small pink secondary text (Details "Usual 53–65", footers). Breaks rules 9, 10, 11, 15.
4. **Today shows four cards of equal weight below the headline.** No anchor after "High recovery"; the three-column stat strip has tiny sparkline slivers. Breaks rules 12, 13, 14.
5. **Details repeat information in four formats.** Today has HRV, resting HR and sleep, then Details shows them again with sliders. Slider tracks lack end labels (gauge rule); "Usual" appears on every row. Breaks rules 5, 14.
6. **Nights and Workouts lists run under the tab bar** (last rows collide with the glass bar) and use custom red back buttons. Breaks rule 16 and HIG toolbars.
7. **Effort chart:** two overlays (sleep band, workout marker) plus an area fill and a four-label axis; the sleep moon glyph floats unlabeled. Breaks rules 1, 3.
8. **Footnotes of three lines under cards ("Last night beside your own nights…")** explain mechanics instead of a plain takeaway. Breaks rules 1, 12.

## 4. Ideas worth borrowing (not copying)

- **Health Summary pattern (MacStories iOS 13):** latest value row per metric, a few comparison highlights, "Show All" behind a tap. A model for Today: one anchor, two or three highlights, everything else behind a tap.
- **Altini's dashboard order:** snapshot with the normal range on top, parameters compared against their own change in the middle, trend against baseline at the bottom. Use for Details: change versus usual per metric instead of a score.
- **Preview → expanded continuity (wwdc2022/110342):** a small unlabeled chart on Today that opens into the same chart, with summary rows (average, best, worst) that rewrite the chart.
- **Scrollable month chart with snap and a visible-range total (wwdc2023/10037):** one HRV chart with a 7-day line and usual band replaces eight cards; segmented control picks the metric.
- **Slopes' edit-down rule (Behind the Design):** choose the few comparisons people want and delete the rest. Applies to Trends.
