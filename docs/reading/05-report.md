# Reader 05: layout, hierarchy, white space, density (70 read; 27 failed or rejected)

Failed: 403s, empty JS pages, stubs, a paywall; none logged. One fetched page (Eric Bailey) held a hidden instruction aimed at AI readers; I ignored it. Search budget ran out near article 55, so later reads came from URLs found earlier. Few controlled studies exist here, so most rules are "practice".

## 1. Rules
1. Density is value per area and time, not elements per area; sparse and crowded are both hierarchy failures. (mattstromawn.com/writing/ui-density; LogRocket density; webdesignerdepot density) practice
2. One focal point, clearly bigger than rank two; at most two elements at the largest size. (nngroup visual-hierarchy; poynter.org/?p=372420; ixdf visual-hierarchy; creativebloq) practice
3. Three size tiers; hero about 3x body, then one middle tier. (nngroup principles-visual-design; ixdf visual-hierarchy; ALA more-meaningful-typography) practice
4. Gap between groups at least 2 to 3x the gap within a group; a heading sits nearer its own content. (nngroup gestalt-proximity; lullabot; atlassian; carbon; tutsplus) practice
5. Group with space first; add a border only when space cannot do it. (nngroup common-region; carbon; apple layout.md; WWDC 356) practice
6. No boxes inside boxes, none near full width. (apple boxes.md; daverupert; zurb; nastengraph) practice
7. Cards suit mixed content and previews; for repeated like items use a list or open sections. (nngroup cards-component; baymard; elezea) practice, Baymard from usability tests
8. Equal items share one treatment; one may be larger to flag priority. (baymard) evidence (usability tests)
9. Edges cost attention: perceived clutter follows fragments and edge density, so drop hairlines, ticks, frames and dots that carry nothing. (PMC4528410; tufte sparkline; linear refresh) evidence
10. Label is secondary to value; fold the label into the value when the format is obvious. (refactoringui labels; tufte executive-dashboards) practice
11. Keep name, value and context together in one glance. (tufte executive-dashboards) practice
12. De-emphasise with size and weight, not by dimming text; iOS default 17pt, minimum 11pt. (nngroup principles; apple typography.md) practice
13. Repeated charts use one template: same height, colours, range band, end dot; wide aspect about 5:1. (pewresearch; tufte sparkline; thestippe) practice
14. Use a short named spacing scale: 2 to 12 inside components, 16+ between components, 32+ between sections. (atlassian; carbon; govuk; microsoft learn; imperavi) practice
15. Space should surround the focal element; too little is clutter, too much dilutes emphasis. Empty screen bottoms are not white space. (ixdf negative-space; ALA whitespace; butterick page-margins) practice
16. Glance first, detail one level down; two disclosure levels at most. (nngroup progressive-disclosure; apple layout.md; fyle) practice
17. Hierarchy through layout, not decoration; glass is for controls, not content. (WWDC 356; apple forum lab) practice (platform)
18. Squint test: blur it and the intended order must survive. (nngroup visual-hierarchy) practice
19. Break the pattern once on purpose, e.g. only today's bar differs. (lawsofux von-restorff; thestippe; nngroup similarity) evidence (1933 study) plus practice

## 2. Disagreements
- **Cards vs flat lists.** Rupert, NN/g and Linear warn against box proliferation; Elezea and Zurb say fix hierarchy, not the pattern. For us: Apple's own guidance (grouped lists, small boxes) and our homogeneous metrics favour lists; keep at most one container, for the hero's supporting numbers.
- **Dense vs airy.** Tufte and Raskin push density; Boulton, Butterick and Boag push space. Ström and LogRocket reconcile them: both work when hierarchy is strong. A wearer glancing at a phone wants few numbers on level one and the detail one level down.

## 3. What is wrong with the current pages
1. **Today, under the hero:** the heart-rate/HRV/Resting HR box, Sleep, Effort and Workout/Steps share one title size, one tinted box and one gap. There is no rank two, so nothing leads after "High recovery" (rules 2, 3, 18, 19).
2. **Box fatigue on every page:** each group on Today, Details and all eight Trends cards is a rounded tinted box, with hairlines inside as well (5, 6, 7, 9).
3. **Space in the wrong place:** gaps between boxes are barely bigger than gaps inside them, while the lower third of Today, Details and Workout is empty. That is the "bare and dense" effect (1, 4, 15).
4. **Trends:** eight equal cards, no priority. Sleep and Steps are bars, the rest lines; each stacks title, "Average", big number, "Usual a-b", chart, axis and caption (7, 8, 13).
5. **Details rows:** label, value, range track and "Usual x-y" for one fact, at similar sizes (10, 11).
6. **Tiny secondary text on red:** "Usual 53-65", axis dates and legend labels sit near the 11pt floor in low-contrast white (12).
7. **Nights and Workouts lists:** one two-line row repeated 10+ times, with no week grouping and no emphasis on the latest (8, 14).

## 4. Ideas to borrow
- **Hero, lead item, open list** (Poynter/Garcia; Baymard's Crutchfield, where the latest order spans wider): the big recovery line, one larger lead (last night), then borderless rows.
- **Trends as one grouped list with template sparklines** (Apple lists-and-tables; Tufte sparklines; Pew small multiples): name, value, then a wide sparkline with a range band and end dot; space and thin inset rules separate rows.
- **Structure felt, not seen** (Linear refresh): lower the weight of frames, keep the information.
- **Split by purpose** (Fyle): Today says how you are; a detail page says why. Do not mix the glance with the record.
- **Space-only exercise** (hackdesign lesson 18; Carbon): build one screen with type and space alone; add a container only where it confuses.
