# Reader 04: how health, sleep, recovery and fitness apps present data

72 articles logged in 04-log.jsonl, each opened and read this session. About 25 fetches failed (403, bot walls, paywall stubs, truncated pages). A further handful were read but too thin to log. The web-search budget ran out near the end, so the last 12 or so came from URLs found earlier. Short names below are log URLs; "Oura help" is support.ouraring.com, and so on.

## 1. Rules (evidence = study or data, practice = expert or vendor opinion)

1. **Lead with one verdict, then its causes, then history.** Eight Sleep leads with the score and in/out of range, then three inputs directly beneath. Oura Today and Vitals, Gentler Streak and Apple Health Insights all follow the same order. Practice. (eightsleep.com/blog/discover-the-2025-spring-release; ouraring.com/blog/new-oura-app-experience; tapsmart Gentler Streak)
2. **Every figure carries its own range.** Oura Vitals, Apple Vitals ("typical range"), Fitbit benchmarks and Athlytic (60-day baseline) all do this. A bare number invites a "what's that?". Practice, backed by the clinician study. (support.apple.com/120142; Oura Vitals help; pmc PMC10731575)
3. **Draw the baseline as a band behind the line, not only as text.** DC Rainmaker wants Garmin's green tunnel in Apple's Training Load. Fitbit shades a typical band per sleep stage. Practice. (dcrainmaker 2024/07; support.google.com/fitbit/answer/14236712)
4. **Name the averaging window beside every average.** Oura uses 30-day, 90-day and all-time windows on different screens, so numbers disagree. Apple Trends is 90 days against 365. Practice. (Oura Vitals help; macworld iOS 13 trends)
5. **Each chart gets one sentence stating its takeaway**, readable without the chart. Apple's HIG and WWDC22 both say it, with Weather as the model. Practice from the platform owner. (HIG charting-data; wwdc2022-110342)
6. **Keep a chart simple and let people reveal more.** Previews are static, with no grid. Detail views add axes and ranges. Preview and detail keep the same style and colours. Practice. (HIG charting-data, charts; wwdc2022-110342)
7. **A number always arrives with a word.** Samsung's bare sleep score was hard to judge until word descriptors were added. Apple, Garmin and Oura all pair each band with a phrase. Practice. (androidauthority galaxy-watch-sleep; support.apple.com apded441a669; Garmin manual)
8. **Group metrics by what they mean, and cap each group.** Oura Readiness uses Recovery, Sleep and Body Balance. Apple Vitals counts outliers per metric and days in range. Fitbit shows "n of 5 in range". Practice. (Oura help 360025589793; 9to5google fitbit-health-metrics-redesign)
9. **Slow metrics go on a separate surface from today's.** Oura My Health, WHOOP Health tab, Apple Insights vs Longevity, Ultrahuman Longevity. Practice, but unanimous across five vendors. (Oura blog; WHOOP community; macrumors ios-27-2)
10. **Stage charts get a total, a window and an honest estimate line.** Show start–end, per-stage time and percent, and say they are estimates. Oura quotes 79% agreement with labs. One cited lab study had WHOOP about 70% right on deep. Evidence, though vendor-reported. (Oura help sleep-stages; askvora; Apple support 108906)
11. **A visible trend still needs a sentence.** A reviewer's HRV fell for five months and the app never said so. Practice, one case. (cyclingnews WHOOP 4.0)
12. **A red or "low" state must not read as failure.** WHOOP users complained that rest was penalised. Oura added Rest Mode. Gentler Streak lets you mark sick or injured. Practice. (community.whoop feedback; Oura blog readiness; sketch.com Gentler Streak)
13. **Do not remove the number when simplifying.** Garmin's Training Status dropped the load figure for vague words and was criticised. Practice. (dcrainmaker garmin-connect-through)
14. **Filler and padding make a screen both dense and bare.** Fitbit's Today was called cluttered yet had too much empty space in cards, and Garmin's filler card duplicated neighbours. Practice. (gadgetsandwearables; 9to5google fitbit-redesign-updates; dcrainmaker)
15. **Show inputs behind a composite.** Specific metrics beat a score, and fewer, well-known ones beat many. Practice. (peterytierney substack; Oura Readiness blog)
16. **Say when a baseline is still forming.** Oura uses population averages until 2–4 weeks pass, and Apple's Trends appear only after enough data. Practice. (Oura Vitals help; Athlytic help)
17. **Use direction plus size.** An arrow alone hides magnitude, and Apple's "Well Below…Well Above" label drew the same complaint. Practice. (macworld trends; dcrainmaker)
18. **Pair colour with another cue and keep one colour to one meaning.** Evidence-grade only as platform guidance. (HIG color, charts)
19. **Glass is for the control layer; content cards use standard material.** (HIG materials)

## 2. Where sources disagree
- **Dashboard vs advice-first.** Ultrahuman and Apple moved to "what to do" leads, while Gentler Streak and Oura keep a data row under a verdict. Best fit: the verdict word plus one plain sentence, then the figures. No coaching engine.
- **Score vs components.** The practitioner view is to show components. Vendors keep one score. The owner has already chosen words, so build them from the components and show those.
- **Customisation.** Garmin and Fitbit users want it, but Oura's lack of it drew only a mild complaint. With three tabs, skip it.
- **Population vs own range.** Fitbit benchmarks use population norms, while Apple, Oura and Athlytic use personal ones. This app has no population data, so use the user's own.

## 3. Current pages against these rules (most serious first)
1. **Today, the three-up Heart rate / HRV / Resting HR card** (rule 14, 4). Three columns, tiny captions ("Today 56–153", "Usual 53–65") and tiny sparklines are dense without saying anything. Heart rate has no verdict.
2. **Today, the stacked cards** (rules 1, 6). Sleep, Effort and Workout each repeat a different chart style at low weight, and Steps is a lone row. The page has no hierarchy below the headline.
3. **Trends, eight same-shaped cards** (rules 5, 8, 14, 17). No takeaway sentence, "Average" labels with no window named, and unlabeled y-ticks on the Sleep and Active minutes bars. HRV and others show a band but no sentence like "inside your usual range".
4. **Details, the HRV/RHR/Sleep dot-on-bar rows** (rules 2, 3). The "usual" is a thin track with a dot, and the range is hard to read against red. A band behind a line would read faster.
5. **Sleep stages chart** (rule 10). Stage lines are fine, but the estimate caveat sits at 12pt and the total asleep is not set apart from awake.
6. **Effort page** (rule 4, 13). "Harder day than usual" has no usual-range figure, and the 250 active minutes bars lack a target line.
7. **Recovery 30-night strip** (rule 17). Good idea, but the High/Normal/Low rows are only 3pt wide and the takeaway "High on 16 of 30 nights" is lost in the card.
8. **Nights and Workouts lists** are structurally right (HIG lists) but dense in text; and the tab bar overlaps the last row.

## 4. Patterns worth borrowing the idea of
- **Gentler Streak's Activity Path:** load as a line inside a green band, with a "swipe to preview four days if you rest". (tapsmart; bgr)
- **Apple Vitals "Metrics + States":** outlier count per metric, and days in High/Typical/Low. A compact way to summarise a month. (support.apple.com/120142)
- **Fitbit "n of 5 in range" gauge** over a list of five overnight metrics. (9to5google fitbit-health-metrics-redesign)
- **Oura Readiness grouping:** three group reads that open to the member metrics. (Oura what-is-readiness)
- **Garmin Body Battery's 24-hour colour-coded timeline** with estimated stretches drawn differently. (the5krunner garmin-body-battery)
