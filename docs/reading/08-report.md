# Reader 08: how people understand data about themselves, and how interfaces should speak to them

70 articles logged in 08-log.jsonl. About 20 fetches were rejected (abstract-only, binary PDF with no text, empty pages, 404s). Search budget ran out partway, so the later reading came from URLs surfaced earlier. Papers marked "evidence" were read in full text. Some are mock-result online experiments.

## 1. Rules

1. **Every number carries its own verdict in words or position.** A bare number was read correctly by only about half of adults (51% spotted an out-of-range A1c in a plain table); low-numeracy readers did far worse. (PMC4137189; PMC2844786) *evidence*
2. **Show one comparison range per metric: the person's usual.** Replacing the standard range with a personal goal range beat showing both (odds ratio 6.8 for locating the result). (PMC6231727; PMC11347896) *evidence*
3. **Range bar with a marker beats a table for "is this fine?"** It lowered urgency for near-normal values and was recommended by a review of 18 studies. Too many colours overload. (PMC11347896; JAMIA 2017 via PMC11347896) *evidence*
4. **Put a plain-words sentence beside the value.** Explanatory text plus visuals cut the engagement drop after results from -0.64 to -0.19. (PMC7399951; Chalmers 541473) *evidence*
5. **Every chart gets a one-line headline stating its single takeaway.** Apple says so, and diabetes users asked for text summaries beside each visual. (Apple charting-data; Apple charts; arXiv 2007.12761) *practice, plus user study*
6. **State the denominator and window, and prefer counts to percentages.** "16 of 30 nights" works. Keep the 30 constant on every screen; "1 in x" with changing x does worse. (PMC4045391; PMC200816; Harvard tipsheet; PMC2775772) *evidence*
7. **Do not colour bad days alarm-red or pass/fail.** Failure-highlighting raised rumination and lowered self-compassion; a labelled reference line improved reflection. (Chalmers 539521; PMC6607598) *evidence*
8. **Uncertainty is a range plus a best estimate, stated in words beside the graphic.** People read a range graphic as one value (36% misread a bracket; 94% right in text). Numeric ranges did not cost trust; verbal hedges might. (Joslyn; PMC6549952; Winton) *evidence*
9. **Sleep totals are trustworthy; stages are not.** Wrist devices detect sleep well but wake poorly. Deep and REM errors exceed 20%, and four-stage accuracy is about 65%. Lead with total and timing, keep stages small and labelled "estimated". (PMC8120339; PMC10820351; PMC10948771) *evidence*
10. **Judge over weeks, not one night.** Clinicians advise trend views. Orthosomnia is real but its prevalence is poorly measured (3 to 14%). (healthcare.utah.edu; PMC9875581; PMC11592250) *practice / weak evidence*
11. **People abandon trackers because of effort, doubtful accuracy and guilt, not because the screens are plain.** Design for gaps: no "you missed" language, a welcome-back view of the last 30 nights. (PMC5428074; Epstein 2015; UW news) *evidence*
12. **Define a physiological metric once, inline.** HRV-style metrics get distrusted when people think of them as feelings. Spell out the abbreviation on first use. (arXiv 2101.05450; Mailchimp; PMC2783983) *evidence / practice*
13. **Charts: data most prominent, few light gridlines, no colour-only encoding, consistent style across metrics, no forced zero baseline on heart rate.** (Apple charts; charting-data; Smashing) *practice*
14. **Minimal is not usable without labels, units and benchmarks.** Keep structure and hierarchy; do not strip context. (Smashing dashboards; Apple design principles: "simplicity isn't minimalism") *practice*
15. **Two disclosure levels at most; keep three or four tabs visible.** Hidden navigation is used far less (57% vs 86% on mobile). (NN/g progressive-disclosure; hamburger-menus; find-navigation) *evidence (NN/g study, n=179)*
16. **Empty and error states say why, what is saved, and what to do next.** No red text, no "oops". (NN/g empty states; WWDC22; GOV.UK problem and unavailable pages; Apple tab-bars: never disable a tab) *practice*
17. **Use "usually" not "normal"; "chance" not "risk"; "6 hours 30 minutes" not 6.5h.** (NHS A to Z; NHS numbers) *practice*
18. **Insight sentences come from fixed rules and show their data.** Free-form LLM anomaly text varied across 10 runs of the same day. (arXiv 2410.14879; ceur Vol-4266) *evidence (small)*

## 2. Where sources disagree

- **Text vs graphic.** Chalmers found text-only matched text plus chart for reflection. Apple, Prioleau and NN/g say text supplements the visual. Fit: text above the chart, chart stays.
- **Precision vs plain words.** NHS says round and use "1 in 7". Gigerenzer and Trevena warn "1 in x" with varying x raises perceived risk. Fit: "X of 30 nights", fixed denominator.
- **Graphics vs tables.** Dolan (PMC3515653) found tables as clear as icon arrays and better than bar charts for small comparisons; the lab-results reviews favour range bars. Fit: range bars for single values, plain lists for Nights and Workouts.
- **Dense vs sparse.** Smashing says dense dashboards suit experts; Nielsen says a dense first mobile screen gets nothing read. This audience is one person checking on a phone, so Nielsen wins.
- **Does tracking cause anxiety?** Ryan (2019) and Hoffmann (2026) found mostly positive or low stress; orthosomnia literature warns. Fit: avoid single-night grades, but do not over-engineer warnings.

## 3. What is wrong with the current pages

1. **Today, Heart rate / HRV / Resting HR card:** three values at 11pt with "Today 56–153" and "Usual 53–65", tiny dot-on-line, no words. Dense with numbers, bare of meaning. Breaks 1, 4, 12.
2. **Today and Details, "Usual" sliders:** the dot sits on a faint grey bar with no stated verdict. Say "In your usual range" or "Above usual". Breaks 1, 2.
3. **Trends: seven stacked chart cards**, each with "Average", a number, a different style (bars, lines, bars, lines). No headline per chart, tiny axis labels, no takeaway. Breaks 5, 13, 14.
4. **Sleep stage chart:** four colours with a separate legend, plus a small disclaimer. Stage colours red-on-red; blue and red collide with the background. Breaks 9, 13.
5. **Recovery 16-of-30 dot grid** is good wording but the High/Normal/Low rows, tiny glyphs and 30-day window repeat on two pages. Breaks 6 (consistency).
6. **Effort page:** the chart's purple block plus red spike has no labelled meaning; the WHO paragraph at the bottom floats unattached to the chart. Breaks 5.
7. **Strap page:** a second Apple Health toggle ("Readings: Saving", Blood oxygen) duplicates system settings, with a disclaimer in tiny type. Breaks HealthKit guidance.
8. **Tab bar:** red capsule on a red page, labels overlap list content on Nights and Workouts. Breaks Apple tab-bar and Liquid Glass colour guidance.
9. **Depth:** Today → Details → Nights → a night is three levels. Breaks 15.

## 4. Patterns worth borrowing (the idea, not the look)

- **Weather-style headline over a chart** ("Chance of light rain in the next hour"): one plain sentence, then the chart. Apple charts and charting-data.
- **Personal range bar** with a marker and one word ("Usual", "Higher than usual"), replacing percentile or population ranges. PMC6231727; PMC11347896.
- **Pixel-grid or dot grid of days** (matrix of day by time) plus a text summary line; 12 of 14 users found the key pattern. arXiv 2007.12761.
- **Event tags overlaid on the heart-rate or HRV chart** to explain spikes. arXiv 2608.03251.
- **Empty state that says what appears here and when** ("First night appears after the strap has been worn to sleep"). NN/g empty states; WWDC22.
