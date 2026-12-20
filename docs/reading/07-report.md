# Reader 07: craft, motion, material, taste

70 articles logged in 07-log.jsonl. 17 fetches failed or were rejected (403s, empty Apple HIG pages that need JavaScript, paywall, index pages). The web-search budget ran out at about article 48, so the last 22 came from URLs surfaced earlier or known directly. A few logged items are thin (Marco Arment 2014, Fluent 2, the Smashing easing piece, the keyframes guide). I weight them lightly below.

## 1. Rules (E = evidence, P = practice)

1. **Glass is for the navigation layer only. Data sits on opaque or near-opaque plates, never glass on glass.** Apple says a glass content layer "muddies hierarchy". NN/g's iOS 26 critique found text over busy backgrounds and text over text were the main legibility failures. P (Apple) + critique. wwdc2025/219, wwdc2025/356, nngroup.com/articles/liquid-glass, macstories iOS 26 review
2. **Tint only the primary action. Put colour in the content layer.** Tinting everything means nothing stands out. wwdc2025/219
3. **Nested radius = parent radius minus padding.** Pinched or flared corners mean a mistake. wwdc2025/356, jakub.kr. P
4. **Hierarchy comes from layout and grouping, not extra backgrounds or borders.** Use one scroll-edge effect per view. wwdc2025/356. P
5. **Elevation in dark UI is lightness, not shadow.** Use at least 4 surface levels, each about 5-8% lighter. Tint shadows to the background hue, never plain grey-black. Use one light source. muz.li, toptal dark UI, joshwcomeau designing-shadows, blakecrosley darkroom. P
6. **Saturated colour vibrates on dark.** Keep text at least 4.5:1 and small text near 7:1. Use two or three unsaturated accents. toptal, blakecrosley darkroom. P
7. **Colour carries meaning only.** One role per colour (Halide's single yellow, Darkroom's one changed-value dot). apple.com/news x6bv1a36, blakecrosley darkroom. P
8. **Show state, not raw data.** Flighty picks what to show by context and gives each state compact, expanded and minimal forms. blakecrosley flighty, developer.apple.com/news 970ncww4. P
9. **Borrow a proven layout from the real world to decide what matters.** Flighty used the airport board, one line per item. Apple news 970ncww4. P
10. **Organise by time horizon with baselines.** Oura's Today, Vitals and My Health, with personal ranges and detail one tap down. ouraring.com/blog. P
11. **Spend delight on one signature moment and use standard controls elsewhere.** Not Boring Habits puts its craft in the check-off only. Joshwcomeau whimsical adds that delight decays, so don't repeat it. Apple news 9ab1g4r3. P
12. **Every animation needs a purpose.** Delight alone is not one. Val Head (uxmatters, alistapart, adobe), NN/g animation-purpose. P
13. **Motion budget.** 100ms for simple feedback, 200-300ms for sheet-sized change, 400ms only for large travel, and never over 500ms. Entrances run longer than exits. The more often it's seen, the shorter. NN/g animation-duration, atlassian, uxmatters, Rauno. P with reasoning; NN/g's 0.1s/1s/10s limits are perceptual (E).
14. **Use springs with bounce 0 as the default. Keep bounce ≤0.4 anywhere. Make everything interruptible and velocity-preserving.** Drill-in and drill-out should be symmetric. wwdc2023/10158, wwdc2018/803, createwithswift. P (Apple)
15. **Skip animation on frequent actions.** Emil's you-dont-need-animations, Rauno, every.to. P
16. **Haptics must pass causality, harmony and utility.** Add feedback only to the core interaction, and test on a device. wwdc2019/810, wwdc2021/10278. P (Apple)
17. **Reduce motion removes decorative, parallax and surprise motion but keeps essential motion.** web.dev prefers-reduced-motion, NN/g animation-duration. P/medical rationale.
18. **Generic tells: identical rounded cards with the same shadow, stock layout, placeholder copy.** Swap test: would anything break if the product name changed? builtin.com, dev.to alanwest. P
19. **Polish is in the unseen.** Hit areas, alignment, tabular numerals, optical balance. buttondown stromawn, jakub.kr, Rauno. P
20. **Beauty buys forgiveness only for small flaws.** The ATM study (252 people) shows looks tracked perceived ease more than real ease. NN/g aesthetic-usability. **E**

## 2. Disagreements

- **Delight vs purpose.** Val Head says delight alone is no purpose. Habits and Any Distance add layered delight. Fit: purpose rules for data screens, one earned moment on Today.
- **Glass.** Apple promotes it; NN/g, Parker and Heer call it a legibility problem. Fit: glass on tab bar only, as Apple itself advises.
- **Custom vs standard.** Arment says standard controls are enough. Habits and Halide invest in custom. Fit: standard components, custom charts only.
- **Bounce.** Apple says keep bounce 0 as default. Disney-principles writers favour overshoot. Fit: bounce 0; overshoot is for energy, wrong for recovery.

## 3. What is wrong with the current pages

1. **Cards read as glass-on-red content** (all pages). Rules 1, 4, 18 broken: every metric lives in the same translucent rounded rectangle.
2. **Nights and Workouts lists run under the floating tab bar** with text colliding (NN/g's text-over-text failure).
3. **Detail page is a stack of equal-weight rows** (HRV, Resting HR, Breathing, Skin temp share one treatment). No state, no lead element. Rule 8 broken.
4. **Trends page repeats one card eight times.** Same chart frame, same "Average" label, same height. That is the swap-test failure and it is why it reads dense.
5. **Small text on red** ("Usual 53-65", axis labels, footers) fails rules 5-6, and the red/blue sleep stage colours are weak for colour-blind viewers.
6. **Bare in the wrong places**: Today has no lead metric beside the word, dead space below Workouts, Strap page is nearly empty.
7. **Blue on red** for Deep sleep and the effort fill is saturated and vibrates; accent should be lightened.

## 4. Ideas to borrow

- **Flighty's state-driven lead.** One line per item and context-chosen content. blakecrosley flighty.
- **Oura's time-horizon tabs with personal baselines**, one daily highlight like a news lead. ouraring.com/blog.
- **Darkroom's value-stepped surfaces with a 1px lighter top edge**, no shadows, colour only for meaning. blakecrosley darkroom.
- **One signature moment** (the recovery word arrives), everything else static. Habits, Joshwcomeau.
- **Whole-surface chart scrubbing** with detent haptics and rubber-banding at the ends. Procreate (gesture over controls), Darkroom, wwdc2018/803, wwdc2019/810.
