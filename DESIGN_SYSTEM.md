# Design System

How the Velar mobile app (`frontend/`) looks, and the rules that keep it consistent. This file
describes the system **as implemented in code**. The sections below cover tokens, components and rules.

All tokens live in `frontend/lib/core/theme/`. Shared components live in
`frontend/lib/shared/widgets/`. Never hard-code a colour, radius, or text style in a screen when a
token exists - add a token instead. To review screens without a device or backend, run the design
preview: `flutter run -d chrome -t tool/preview_main.dart` (canned sample data; URL flags
`?theme=light|dark`, `?signedOut=1`, `?empty=1`).

## 1. Principles

- **Boxes only where they mean something.** The Overview summary card is the one boxed hero;
  lists (signals, transactions) are hairline-divided rows, not stacks of cards. No rows of equal
  stat tiles or icon-tile feature cards.

- **One theme at a time, applied everywhere.** Light and Dark are full palettes; the Theme setting
  (Light / Dark / Auto) recolours every screen. There are no fixed dark islands in a light screen.
- **Numbers are the product.** Amounts use Space Grotesk with tabular figures so columns of money
  align. Currency is always `₹` with Indian grouping (`₹80,634`) and a true minus sign before the
  symbol (`−₹4,500`).
- **Readable first.** Body copy is 16px+, captions 13px, nothing a user must read under 12px. Text
  colours clear 4.5:1 on their surface in both themes.
- **Colour is never the only signal.** Direction is carried by sign and glyph (`▲`, `↗`, `+`/`−`);
  categories carry an icon as well as a hue.
- **Grounded, not decorative.** No donut charts, no invented metrics. Every figure maps to a
  backend field. No controls that do nothing.
- **No logo inside the app.** The logo mark lives on the launcher icon only; in-app branding is the
  "Velar" wordmark on splash and onboarding.
- **Sentence case.** Section titles, labels and chips are sentence case ("Where it went",
  "Money out"); backend codes are humanized before display (`category_spike` → "Category spike").

## 2. Colour - `AppColors`

`AppColors` exposes the active palette through getters. The app root (`main.dart`'s
`_PaletteScope`) calls `AppColors.useBrightness` with the resolved theme brightness and rebuilds
the tree when it flips, so screens just read `AppColors.x`. Values are OKLCH (`oklch.dart`).

| Token | Use |
|---|---|
| `bg` | Screen background |
| `surface` | Cards, sheets, fields, the tab bar |
| `surface2` | Raised element on a surface: pills, icon buttons, insets, search field |
| `surface3` | Strongest neutral: switch track, bar tracks, drag handle, outlined-button border |
| `hairline` | 1px borders and dividers |
| `text` / `textMuted` / `textFaint` | Primary / secondary / tertiary text (all ≥ 4.5:1) |
| `accent` | Brand, positive, "money kept", primary buttons, active states |
| `accentDim` | Links, secondary bars, the Food category |
| `accentInk` | Text and icons on an `accent` fill (white in light, deep green in dark) |
| `accentTint` | Soft accent background: active tab pill, headline card, empty-state tile |
| `rose` | Outflow, negative, error, destructive |
| `amber` | "Watch" signals, warnings |
| `violet`, `sky` | Category hues |
| `*Tint` / `*Ink` | Badge and banner background with matching text (`amberTint`/`amberInk`, …) |
| `skeletonBase` / `skeletonHighlight`, `glow`, `scrimHeavy` / `scrimMedium`, `shadow` | Loading shimmer, Analysing glow, sheet scrims, shadow hue |

Use `AppColors.isDark` only for alpha tweaks (e.g. a tint's opacity); never branch layout on it.

**Category colours** come only from `AppColors.forCategory(name)`, and glyphs only from
`categoryIcon(name)` (`shared/widgets/category_icon.dart`): Food/Friends → `accentDim`,
Travel/Personal Care/Education → `violet`, Bills/Healthcare/Utility → `amber`,
Shopping/Entertainment/Subscription → `sky`, Income → `accent`, anything else → `rose`.

The Android launch window uses `@color/launch_background` (`values/colors.xml` light,
`values-night/colors.xml` dark) - keep both in sync with each palette's `bg`.

## 3. Typography - `AppTypography`

Two families via `google_fonts`; every style applies tabular figures. Names are roles, not sizes.

| Family | Style | Size / weight | Use |
|---|---|---|---|
| Space Grotesk | `amountHero` | 46 / 700 | The one number a screen is about (net flow) |
| | `amountLarge` | 36 / 700 | Hero amount on secondary screens |
| | `amountMedium` | 21 / 700 | Stat tiles, card totals |
| | `amount` / `amountSmall` | 18 / 16, 600 | Secondary totals / row amounts |
| | `display`, `title`, `titleSmall` | 32, 28, 22 / 700 | Auth headlines, screen titles, sheet & empty-state titles |
| | `headline` | 18 / 600 | Section titles, back-header titles |
| | `wordmark` | 17 / 700 | "Velar" |
| Manrope | `bodyLarge`, `body`, `bodySmall` | 17, 16, 14 | Reading text; inputs use `body` (16px also stops iOS zoom-on-focus) |
| | `label` | 16 / 600 | Row titles, setting names, field values |
| | `button`, `buttonSmall` | 16, 14 / 700 | Buttons, links, chips |
| | `caption`, `captionStrong` | 13 / 500, 700 | Meta, timestamps, field labels, small section labels |
| | `overline`, `badge` | 12, 11 / 700 | Numbered steps, tags inside badges |

Colour is applied at the call site (`.copyWith(color: AppColors.text)`). Text scaling is clamped
to 0.85–1.25× app-wide (`main.dart`) so hero amounts can't overflow.

Formatting helpers live in `lib/core/utils/formatters.dart` (`formatCurrency`,
`formatPeriodRange` - "Nov 2026" for one month, "Oct – Nov 2026" for a range - `formatDayHeader`
"Sun, 29 Nov", time labels). Use them rather than building strings by hand.

## 4. Spacing, radius, elevation

- **Spacing - `AppSpacing`:** `xs 4 · sm 8 · smd 12 · md 16 · gutter 20 · lg 28 · xl 36`, plus
  `section 32` between a screen's top-level sections. The screen side gutter is always `gutter`.
  Tab bodies end with `navClearance` (24) plus `MediaQuery.padding.bottom`, which carries the
  floating tab bar's height (the shell uses `Scaffold(extendBody: true)`).
- **Radius - `AppRadius`:** `chip 10 · field 14 (fields, icon tiles) · button 16 · card 22 ·
  sheet 28` (top corners only) `· pill` (filter chips, segmented control, period pill).
  Tighter on inner elements, softer on containers.
- **Elevation - `AppShadows`:** `flat`, `card`, `sheetLight`, `floatingNav`, tinted with
  `AppColors.shadow` from a single light source above. In dark mode every set is empty -
  dark surfaces separate with `hairline` borders instead.

## 5. Components - `lib/shared/widgets/`

| Component | What it is | Notes |
|---|---|---|
| `PrimaryPillButton` / `SecondaryPillButton` | Filled accent button (54px) / outlined button (52px), 16px radius | `loading:` shows a spinner and blocks taps; pressed/focused states draw an overlay (ink splashes are off) |
| `TextActionLink` | Text link in a 44px hit area | "See all", "Change", "Open →" |
| `BottomTabBar` | Floating pill (64px) inset 20px from the edges; one accent-tint indicator slides under the active tab; icon + label on every tab | Exactly three tabs. Profile is reached from the avatar, never a tab |
| `ChoicePill` | Filter chip, 40px, selected = filled with `text` colour | Optional `trailingIcon` for pickers/sorts. Signals and Activity filters |
| `PeriodPill` | Header period selector (dot + label + caret) | Opens the period switcher sheet |
| `SignalCard` | One insight in a hairline-divided list - no box: kind glyph + "Watch · Category spike", the message in `bodyLarge`, optional evidence/action | Pass `divider: i > 0`. `SignalCard.humanize` turns backend types into labels |
| `CategoryBarRow` | Icon tile + name + amount, bar relative to the largest category, "31% of spending · ↑ 12% vs last period" | Spending views pass `StatementAnalytics.spendingBreakdown` (Income excluded) |
| `CategoryIconTile` / `categoryIcon` | Rounded-square category glyph on a tint of its hue | |
| `VelarListRow` | Avatar + two lines + trailing amount + optional badge | Activity lists rows under each day header, separated by inset hairlines - no card |
| `AvatarChip` | Initials avatar for the user and merchant rows | |
| `DeltaChip`, `MicroBadge` | Tinted chip with a direction glyph / small square-cornered tag | |
| `SectionHeader` | `headline` section title + optional trailing action or note | Marked as a semantic header |
| `ToggleRow` | Settings row with a switch | Every toggle must change real behaviour - no decorative switches |
| `VelarSegmentedControl` | Pill segmented control, 40px segments (Theme, API server) | Defined in `toggle_row.dart` |
| `ProgressRing`, `SweepProgressBar`, `PulsingDot` | Job progress ring, upload bar with shine, live "analysing" dot | |
| `SkeletonBox` | Shimmer placeholder | Use for loading states instead of spinners inside content |
| `EmptyState`, `ErrorRetry` | No-data state (accent icon tile, title, one line); error with a Retry action | A screen whose main load fails renders `ErrorRetry` so it is recoverable without restarting the app |
| `ScreenBackHeader` | 44px back button on `surface2` + title | |
| `showVelarSheet` / `VelarSheetChrome` | Modal sheet: 28px top radius, drag handle, opened on the root navigator | Sheets always cover the tab bar - pass `useRootNavigator: true` to any raw `showModalBottomSheet` too |

Text fields get their fill, borders (2px accent on focus, rose on error) and padding from
`AppTheme`'s `inputDecorationTheme`; screens pass only `hintText` and suffix icons.

## 6. Screens

Every screen draws its own header on `bg`; Material `AppBar` is not used. Overview puts the net
flow, flow bar and Sent/Received in one summary card under the period pill and avatar; the change
chip's arrow follows net flow itself and its colour says whether that is good (accent) or bad
(rose).

## 7. Motion

Implemented with `flutter_animate` and custom painters: signals rise 6px and fade in (240ms,
60ms stagger), bars grow from the baseline (420ms), the tab indicator slides (260ms), chips animate
their fill (180ms), skeletons shimmer on a 1.4s loop. **Reduced motion is honoured:** start
effects with `.animateIn(context)` (not `.animate()`) and size durations with
`motionDuration(context, …)` (`core/theme/motion.dart`); with the OS setting on, effects land on
their end state, loops and shimmer stop, and the upload bar drops its shine. Android page transitions use
`FadeForwardsPageTransitionsBuilder`. Material ink splashes are off app-wide (`NoSplash`); pressed
states come from button overlays instead.

## 8. Accessibility

- Text colours clear 4.5:1 on `bg` and `surface` in both palettes. Category hues used for text or
  thin bars are darkened in the light palette for the same reason.
- Tap targets are at least 44px: links (`TextActionLink`), chips (44px row), back and icon
  buttons, the avatar button, tab bar items (68px tall).
- Category hues are never the only identifier - the name, icon and amount are always shown.
- Icons that act as buttons carry a `tooltip` or `Semantics(label:)` (e.g. "Open profile",
  "Edit name", "Show password"). Section titles are semantic headers; chips and segments expose
  `selected`.
- Icons are Material Rounded glyphs - never emoji or text symbols (`✦`, `!`, `›`).
- Respect the OS reduced-motion setting (§7).

## 9. Known gaps

- **The in-app Theme setting doesn't reach the native launch window.** Android's launch colour
  follows the *system* night mode; with the app forced to Light on a dark-mode phone (or the
  reverse) the first frame flashes the other colour. iOS's launch screen is unchanged.
