# Design guidelines

Drawn from more than 500 articles, papers and platform pages read in December 2026: Apple's guidelines and WWDC sessions,
data-visualisation writing (Datawrapper, Wilke, Tufte, Few, Storytelling with Data, newsroom style guides), dashboard
and layout writing (Nielsen Norman Group, Smashing, A List Apart, Baymard), teardowns of WHOOP, Oura, Apple Health,
Garmin, Fitbit and Gentler Streak, typography and colour (Butterick, WCAG, APCA), craft and motion writing, and
open-access research on how people read their own health numbers. Every source is in `docs/reading/`, one line each,
with what it taught. **E** marks a rule backed by a study or data; **P** marks expert or platform practice.

The fixed choices still hold: flowing red light, white text, blue only as a small accent, recovery in words, live heart
rate, effort instead of stress, Apple's own components, no badges.

## Why the last pages failed

"Bare and dense at once" has one cause: no hierarchy. Every block was the same rounded glass box, at the same weight,
with the same gap, filled with small labels, ranges and sliders that each needed decoding. So the page had many parts and
little meaning, and space was left at the bottom instead of around what mattered. Density is meaning per area, not parts
per area.

## Page structure

1. **The answer, then the reasons, then the record.** Every page opens with its verdict in words, then the two or three
   figures behind it, then history one tap away. WHOOP, Oura, Eight Sleep and Apple Health all use this order. (P)
2. **One focal point a page, clearly larger than anything else.** At most two things at the largest size. Blur the page:
   the intended order must survive. (P)
3. **Hold the first screen to three to five groups, four items at most in a group.** Sparse feels pointless; dense is not
   glanceable. Fill each group with a figure, its usual and a word, not more groups. (P, Apple)
4. **Two levels at most.** Tab, then one detail page. A detail page may link to its record list, never deeper chains of
   summaries. Keep all three tabs visible. Hidden navigation was used 57% of the time against 86% for visible (NN/g, 179
   people). (E)
5. **Slow figures live in Trends, daily ones on Today.** Oura, WHOOP, Apple and Ultrahuman all split them. (P)

## Surfaces

6. **Glass is for navigation only.** The tab bar, navigation bar and back button are Liquid Glass. Content never is: text
   on glass over moving colour fell as low as 1.5:1 in measurements, and Apple made its own bars more opaque mid-beta.
   (E, P)
7. **The light carries the answer; a dark sheet carries the evidence.** The verdict sits straight on the light. Below it,
   one opaque sheet rises over the light and holds every figure and chart. One container per page, not a box per item.
   (P: NN/g common region, Apple layout, Baymard)
8. **Group with space before lines, and lines before boxes.** The gap between groups is at least twice the gap inside one.
   No boxes inside boxes. (P)
9. **Comparable things go in aligned rows, not cards.** Overnight readings, trends, nights and workouts are rows on one
   template. (P, E from Baymard's usability tests)

## Numbers

10. **Every number arrives with a word.** "68 ms, above usual", never a bare figure or a dot on a track. Only half of
    adults spotted an out-of-range value in a plain table. (E)
11. **One comparison: the wearer's usual.** Personal ranges beat population ones, and showing one range beat showing two
    (odds ratio 6.8). Name the window: "your last 30 nights". (E)
12. **Counts over percentages, with a fixed denominator.** "High on 16 of 30 nights". (E)
13. **Say direction in plain words, never grade it.** "Lower than usual", not "good" or "bad". A low day must not look
    like failure: no alarm red, no pass and fail. Highlighting failures raised rumination. (E)
14. **Keep the number when simplifying.** Garmin was criticised for swapping its load figure for vague words. (P)
15. **Tabular digits for any figure that sits in a column or changes live.** One duration format: "7h 5m". One time
    format: "0:21–8:03". Units small but not thin. (P)
16. **Define a measure once, inline.** "HRV" is spelt out on the page that explains recovery. (E)

## Charts

17. **One chart, one question, and a sentence that answers it above the chart.** Focused charts made viewers about 2.5
    times likelier to state the point than merely tidy ones (24 people). Apple Weather is the model. (E, P)
18. **Grey everything, then light what matters.** History dim, today bright. One or two highlights a chart. (P)
19. **Label where things are.** Name sleep stages on their rows and stretches inside their band; no legends, no
    unexplained symbols. (P)
20. **Usual is one shaded band behind a line, labelled once.** Not a range repeated as text under every figure. (P)
21. **Bars from zero for amounts (sleep, minutes, steps); lines for body readings (HRV, resting heart rate, breathing,
    temperature).** No fill under a line that doesn't start at zero. (P)
22. **A small chart has no axes or grid; the same chart opened keeps its shape and colours and adds about four gridlines,
    times and a readout under the finger.** (P, Apple)
23. **Repeated charts share one template:** same height, same days across, same band, same end dot. (P)
24. **Familiar forms only.** Line, bar, band, a strip of days. Linear beat radial on phones (100 people). (E)
25. **Sleep stages are estimates.** Lead with time asleep and the hours; keep stages smaller and say they are estimated.
    Wrist stage errors exceed 20%. (E)

## Type and colour

26. **Few sizes, clear steps.** Hero, figure, headline, body, footnote: five at most, none within 3pt of another, nothing
    lighter than regular. (P)
27. **Contrast is measured, not judged.** Text 4.5:1, chart marks 3:1, measured at the brightest point of the light. (E)
28. **Colour carries one meaning.** Red is effort, blue is deep sleep and time asleep, white is everything else. Never
    colour alone: a word or a position says it too. Saturated blue on red vibrates, so blue only on the dark sheet. (P)

## Craft

29. **One signature moment.** The recovery words settle in when Today opens. Everything else is still or standard. (P)
30. **Motion has a job.** 200 to 300 ms for a change in place, springs without bounce, all interruptible; Reduce Motion
    stills the light and the words. Haptics only for scrubbing a chart. (P, Apple)
31. **Empty states say what will appear and when.** No "oops", no red text. (P)
32. **Every screen survives a screenshot.** A stranger, with no explanation, can say what it means. (P)
