# Flux — UI Design System Documentation
**Version:** 1.0
**App:** Flux — Personal Finance OS
**Platform:** Flutter (Android + iOS)
**Last Updated:** March 2026

---

## Table of Contents

1. [Design Philosophy](#1-design-philosophy)
2. [Color System](#2-color-system)
3. [Typography](#3-typography)
4. [Spacing & Layout](#4-spacing--layout)
5. [Border Radius](#5-border-radius)
6. [Elevation & Shadows](#6-elevation--shadows)
7. [Motion & Animation](#7-motion--animation)
8. [Component Library](#8-component-library)
9. [Screen Designs](#9-screen-designs)
10. [Navigation System](#10-navigation-system)
11. [Theme System (Dark / Light)](#11-theme-system-dark--light)
12. [Iconography](#12-iconography)
13. [Micro-interactions](#13-micro-interactions)
14. [Ad Placement Rules](#14-ad-placement-rules)
15. [Flutter Implementation Notes](#15-flutter-implementation-notes)

---

## 1. Design Philosophy

### Core Aesthetic
**Minimal · Monochromatic · Premium**

Flux follows a "dark-first, high-contrast" design language. The aesthetic borrows from:
- The **minimal black/white structure** of the third reference (clean transaction rows, bold amounts, simple forms)
- The **green accent system and card components** from the first reference (PennyWise) — the high-contrast accent on dark backgrounds
- A **premium, editorial feel** with generous whitespace and restrained use of color

The UI never competes with the user's financial data. Numbers are always the hero. Color is used only to encode meaning (credit, debit, warning), never decoration.

### Design Principles

**1. Numbers First**
The balance, amounts, and deltas are always the largest, most prominent elements on screen. UI chrome recedes.

**2. Encode, Don't Decorate**
- Accent color (lime green / dark green) = positive / income / active
- Red = expense / debit / warning
- Blue = subscription / informational
- Gray = neutral / structural

**3. Offline-Ready Feel**
Every screen has a skeleton state. Loading never blocks — the UI shows cached data immediately with a subtle refresh indicator.

**4. Trust Through Clarity**
Financial apps must feel trustworthy. Achieve this with: tight alignment, consistent spacing, no clutter, no unnecessary decorative elements.

**5. One Primary Action Per Screen**
Each screen has exactly one primary CTA (large, high-contrast button). Secondary actions are text or icon-only.

---

## 2. Color System

### 2.1 Semantic Color Tokens

| Token | Dark Mode | Light Mode | Usage |
|---|---|---|---|
| `colorBg` | `#0a0a0a` | `#f4f4f0` | Page background |
| `colorBg2` | `#111111` | `#ffffff` | Card / surface background |
| `colorBg3` | `#1a1a1a` | `#ebebeb` | Input / list item background |
| `colorBorder` | `rgba(255,255,255,0.07)` | `rgba(0,0,0,0.07)` | Default border |
| `colorBorder2` | `rgba(255,255,255,0.12)` | `rgba(0,0,0,0.12)` | Hover / focus border |
| `colorText` | `#f0f0f0` | `#0a0a0a` | Primary text |
| `colorText2` | `rgba(240,240,240,0.50)` | `rgba(10,10,10,0.50)` | Secondary / muted text |
| `colorText3` | `rgba(240,240,240,0.25)` | `rgba(10,10,10,0.25)` | Hint / label text |
| `colorAccent` | `#c6f135` | `#2a7a00` | Primary accent (income, active, CTA) |
| `colorAccent2` | `#a8d41e` | `#1f5e00` | Accent hover state |
| `colorAccentDim` | `rgba(198,241,53,0.12)` | `rgba(42,122,0,0.10)` | Accent tinted background |
| `colorRed` | `#ff5a5a` | `#d93636` | Expense, debit, danger |
| `colorRedDim` | `rgba(255,90,90,0.12)` | `rgba(217,54,54,0.10)` | Red tinted background |
| `colorBlue` | `#5a9dff` | `#1a6bcc` | Subscription, info |
| `colorBlueDim` | `rgba(90,157,255,0.12)` | `rgba(26,107,204,0.10)` | Blue tinted background |

### 2.2 Flutter Color Definitions

```dart
// In your AppTheme class

// Dark Theme
static const darkBg        = Color(0xFF0A0A0A);
static const darkBg2       = Color(0xFF111111);
static const darkBg3       = Color(0xFF1A1A1A);
static const darkAccent    = Color(0xFFC6F135);
static const darkAccent2   = Color(0xFFA8D41E);
static const darkText      = Color(0xFFF0F0F0);
static const darkText2     = Color(0x80F0F0F0); // 50% opacity
static const darkText3     = Color(0x40F0F0F0); // 25% opacity
static const darkRed       = Color(0xFFFF5A5A);
static const darkBlue      = Color(0xFF5A9DFF);
static const darkBorder    = Color(0x12FFFFFF); // 7%
static const darkBorder2   = Color(0x1FFFFFFF); // 12%

// Light Theme
static const lightBg       = Color(0xFFF4F4F0);
static const lightBg2      = Color(0xFFFFFFFF);
static const lightBg3      = Color(0xFFEBEBEB);
static const lightAccent   = Color(0xFF2A7A00);
static const lightAccent2  = Color(0xFF1F5E00);
static const lightText     = Color(0xFF0A0A0A);
static const lightText2    = Color(0x800A0A0A); // 50%
static const lightText3    = Color(0x400A0A0A); // 25%
static const lightRed      = Color(0xFFD93636);
static const lightBlue     = Color(0xFF1A6BCC);
static const lightBorder   = Color(0x120A0A0A);
static const lightBorder2  = Color(0x1F0A0A0A);
```

### 2.3 Color Usage Rules

- **Never use accent color purely decoratively.** Accent = positive financial meaning.
- **Red is reserved for money leaving your pocket** (expenses, debits, overdue). Do not use for other error states — use a muted amber for non-financial warnings.
- **Blue is reserved for subscriptions and informational content** only.
- **Background tints** (`colorAccentDim`, `colorRedDim`, `colorBlueDim`) are used for icon backgrounds and highlighted list items. Never as full card backgrounds.
- The **balance card** is the only full-surface use of accent color. In light mode, it inverts to black to maintain contrast.

---

## 3. Typography

### 3.1 Font Families

| Role | Family | Import |
|---|---|---|
| Primary / Display | **DM Sans** | Google Fonts |
| Monospace / Data | **DM Mono** | Google Fonts |

**Flutter pubspec.yaml:**
```yaml
google_fonts: ^6.1.0
```

**Flutter usage:**
```dart
import 'package:google_fonts/google_fonts.dart';

final textTheme = GoogleFonts.dmSansTextTheme();
final monoStyle = GoogleFonts.dmMono();
```

### 3.2 Type Scale

| Name | Size | Weight | Letter Spacing | Line Height | Usage |
|---|---|---|---|---|---|
| `display` | 38sp | 600 | −1.5 | 1.1 | Balance amounts, hero numbers |
| `h1` | 22sp | 600 | −0.5 | 1.2 | Screen titles, user name |
| `h2` | 18sp | 600 | −0.3 | 1.3 | Section headings, card titles |
| `h3` | 14sp | 600 | 0 | 1.4 | List item names, card labels |
| `body` | 13sp | 400 | 0 | 1.6 | Descriptions, notes, body text |
| `caption` | 11sp | 500 | +1.0 | 1.5 | Uppercase labels, metadata |
| `micro` | 10sp | 500 | +0.8 | 1.4 | Timestamps, sub-labels |
| `mono` | 13sp | 400 | 0 | 1.5 | Dates, times, transaction IDs |

### 3.3 Flutter TextStyle Definitions

```dart
static TextStyle display = GoogleFonts.dmSans(
  fontSize: 38, fontWeight: FontWeight.w600, letterSpacing: -1.5, height: 1.1,
);
static TextStyle h1 = GoogleFonts.dmSans(
  fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.5,
);
static TextStyle h2 = GoogleFonts.dmSans(
  fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.3,
);
static TextStyle h3 = GoogleFonts.dmSans(
  fontSize: 14, fontWeight: FontWeight.w600,
);
static TextStyle body = GoogleFonts.dmSans(
  fontSize: 13, fontWeight: FontWeight.w400,
);
static TextStyle caption = GoogleFonts.dmSans(
  fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 1.0,
);
static TextStyle mono = GoogleFonts.dmMono(
  fontSize: 13, fontWeight: FontWeight.w400,
);
```

---

## 4. Spacing & Layout

### 4.1 Base Unit
**Base unit = 4dp.** All spacing values are multiples of 4.

| Token | Value | Usage |
|---|---|---|
| `space4` | 4dp | Icon gap, tight row gap |
| `space8` | 8dp | List item gap, chip gap |
| `space12` | 12dp | Between label and input, card internal gap |
| `space16` | 16dp | Standard section padding, card padding |
| `space20` | 20dp | Card padding (primary cards) |
| `space24` | 24dp | Large card padding, screen section gap |
| `space32` | 32dp | Between major sections |
| `space48` | 48dp | Screen top padding, hero section margin |

### 4.2 Screen Padding
```dart
static const EdgeInsets screenPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 16);
static const EdgeInsets cardPadding   = EdgeInsets.all(20);
static const EdgeInsets listItemPad   = EdgeInsets.symmetric(horizontal: 14, vertical: 12);
```

### 4.3 Grid System
- Single-column layout for all phone screens
- Home screen: 2-column grid for mini stat cards only
- Calendar: 7-column grid (days of week)
- Category icons: 4-column grid

---

## 5. Border Radius

| Token | Value | Usage |
|---|---|---|
| `radiusXs` | 8dp | Small buttons, icon backgrounds, chips |
| `radiusSm` | 12dp | List items, input fields, notification cards |
| `radiusMd` | 20dp | Primary cards, balance card, action buttons |
| `radiusLg` | 44dp | Phone frame outer radius |
| `radiusPill` | 100dp | Badges, tab nav, category chips, FAB |

```dart
static const radiusXs   = BorderRadius.all(Radius.circular(8));
static const radiusSm   = BorderRadius.all(Radius.circular(12));
static const radiusMd   = BorderRadius.all(Radius.circular(20));
static const radiusLg   = BorderRadius.all(Radius.circular(44));
static const radiusPill = BorderRadius.all(Radius.circular(100));
```

---

## 6. Elevation & Shadows

Flux uses **borders instead of drop shadows** for most UI. Drop shadows are used sparingly for floating elements only.

| Use case | Shadow |
|---|---|
| Default card | None — border only (`colorBorder`) |
| Hovered card | Border upgrade to `colorBorder2` |
| Balance card (accent) | `0 20px 60px rgba(198,241,53,0.25)` |
| FAB button | `0 8px 24px rgba(198,241,53,0.40)` |
| Primary button hover | `0 12px 40px rgba(198,241,53,0.35)` |
| Phone frame (web) | `0 40px 80px rgba(0,0,0,0.40)` |

**Light mode shadows** use the accent at 25% opacity rather than full lime-green.

---

## 7. Motion & Animation

### 7.1 Easing Curve
All transitions use a single spring-inspired easing:
```dart
const Curve fluxCurve = Cubic(0.16, 1.0, 0.3, 1.0);
// Equivalent: cubic-bezier(0.16, 1, 0.3, 1)
// Character: Fast entry, slight overshoot, elegant settle
```

### 7.2 Duration Scale

| Name | Duration | Usage |
|---|---|---|
| `micro` | 150ms | Hover states, color transitions |
| `standard` | 350ms | All standard transitions (border, background, transform) |
| `enter` | 600–700ms | Screen entrance, card appear |
| `ambient` | 4000ms+ | Background pulse, shimmer, loop animations |

### 7.3 Screen Entrance Pattern
All screens use a staggered `FadeTransition` + `SlideTransition` from Y+30dp:
```dart
// Stagger each card by 100ms
// Card 1: delay 0ms
// Card 2: delay 100ms
// Card 3: delay 200ms
// Balance amount: delay 400ms with count-up animation
```

### 7.4 Specific Animations

**Balance card pulse (ambient):**
```dart
// Two overlapping circles, scale 1.0→1.1, opacity 0.5→0.3
// Duration: 4s, easing: easeInOut, repeat infinite alternate
```

**Balance amount count-up:**
```dart
// On page load, animate from 0 to final value
// Duration: 800ms, curve: Curves.easeOut
// Use AnimatedSwitcher or Tween<int>
```

**Transaction list stagger:**
```dart
// Each item: fadeIn + slideInFromX(+16dp)
// Delay: index × 80ms
// Duration: 400ms
```

**Balance card hover (web / tablet):**
```dart
// scale: 1.0 → 1.01
// shadow: none → 0 20px 60px rgba(accent, 0.25)
```

**FAB rotation:**
```dart
// On hover/press: rotate 45deg (transforms + icon to ×)
// Duration: 300ms
```

**Calendar day tap:**
```dart
// Scale: 1.0 → 0.9 → 1.0
// Duration: 200ms, curve: bounceOut
```

**Progress bar fill (on screen enter):**
```dart
// Width: 0% → target%
// Duration: 1000ms, curve: Cubic(0.16, 1, 0.3, 1)
// Delay: 300ms after screen enter
```

**Shimmer loading:**
```dart
// Background gradient sweeps left to right
// Colors: colorBg3 → colorBorder2 → colorBg3
// Duration: 1500ms, repeat infinite
```

**Page transition:**
```dart
// Shared axis: Z axis (scale fade)
// Outgoing: scale 1.0→0.95, opacity 1→0
// Incoming: scale 1.05→1.0, opacity 0→1
// Duration: 350ms
```

### 7.5 Reduced Motion
Wrap all animations in `MediaQuery.of(context).disableAnimations` check:
```dart
final reduceMotion = MediaQuery.of(context).disableAnimations;
final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 350);
```

---

## 8. Component Library

### 8.1 Balance Card
```
┌─────────────────────────────────┐
│  TOTAL BALANCE                  │  ← caption, 50% opacity
│                                 │
│  ₹42,384                        │  ← display, 38sp, bold
│                                 │
│  [+₹3,200 this month]           │  ← badge chip, 11sp
│                                 │
│              ◎  ◎  (bg circles) │
└─────────────────────────────────┘
Background: colorAccent (dark) / #0a0a0a (light)
Text: #0a0a0a (dark) / #f0f0f0 (light)
Radius: radiusMd (20dp)
Padding: 22dp all
Aspect: ~1.8:1
Interaction: scale(1.01) on tap, ripple
```

### 8.2 Mini Stat Card
```
┌───────────────────┐
│  INCOME           │  ← caption
│  ₹55,000          │  ← 18sp, w600, colorAccent
│  This month       │  ← micro, colorText3
└───────────────────┘
Background: colorBg3
Border: 1px colorBorder
Radius: radiusSm (12dp)
Padding: 14dp
Width: (screenWidth - 20×2 - 10 gap) / 2
```

### 8.3 Transaction List Item
```
┌──────────────────────────────────────────┐
│  [icon]  Name            −₹349           │
│          Today · 1:23 PM · Food          │
└──────────────────────────────────────────┘
Height: 60dp
Background: colorBg3
Border: 1px colorBorder → colorBorder2 on hover
Radius: radiusSm (12dp)
Padding: 12dp horizontal, 12dp vertical
Icon: 36×36dp, radiusXs (8dp), tinted bg
Amount: colorRed for debit, colorAccent for credit
Tap: translateX(+4dp) + border upgrade
```

### 8.4 Subscription Item
```
┌───────────────────────────────────────────┐
│ ║ [logo]  Netflix          ₹649           │
│          Monthly · Apr 5  [Active]        │
└───────────────────────────────────────────┘
Left accent bar: 3dp wide, colorAccent (active) / colorBlue (trial) / colorRed (due)
Logo: 36×36dp, rounded 10dp
Badge: pill, 9sp, tinted
Tap: translateX(+4dp)
```

### 8.5 Calendar Day Cell
```
Normal:    number + up to 2 dot indicators
Today:     filled circle, colorAccent bg, #0a0a0a text
Selected:  colorBg3 bg + colorAccent border
Other month: colorText3

Dot sizes: 4×4dp, gap 2dp
Dot colors: colorRed (expense) · colorBlue (sub) · colorAccent (income)
```

### 8.6 Calendar Event Row
```
┌──────────────────────────────────────────┐
║ [icon]  Netflix                 −₹119    │
         Subscription · Auto-deducted       │
└──────────────────────────────────────────┘
Left border: 3dp, color matches type
Padding: 10dp vertical, 12dp horizontal
```

### 8.7 Primary Button
```
┌─────────────────────────────────────────┐
│           Save Expense                  │
└─────────────────────────────────────────┘
Height: 52dp
Width: full width
Background: colorAccent
Text: #0a0a0a, 15sp, w600
Radius: radiusMd (20dp)
Hover: shadow + translateY(−1dp)
Press: scale(0.97), duration 200ms
Ripple: white at 12% opacity
```

### 8.8 Category Chip (Horizontal Scroll)
```
[🍕 Food]  [🛒 Shopping]  [🚗 Transport]
Height: 36dp
Padding: 8dp vertical, 14dp horizontal
Background default: colorBg3, border colorBorder, text colorText2
Active: colorAccentDim bg, colorAccent border, colorAccent text
Radius: pill (100dp)
```

### 8.9 Status Badges
| Variant | Background | Text | Usage |
|---|---|---|---|
| `active` | `colorAccentDim` | `colorAccent` | Active subscription, successful |
| `due` | `colorRedDim` | `colorRed` | Due today, overdue |
| `trial` | `colorBlueDim` | `colorBlue` | Trial period |
| `paused` | `colorBg3` | `colorText2` | Paused subscription |
| `solid` | `colorAccent` | `#0a0a0a` | New, highlight |

Height: 20dp, padding 3dp v + 8dp h, radius pill

### 8.10 Toggle Switch
```
Track: 44×24dp, radius pill
Knob: 18×18dp circle, 2dp inset
Off: colorBg3 bg, colorText2 knob
On: colorAccent bg, #0a0a0a knob
Knob translation: 22dp (off→on)
Transition: 350ms spring
```

### 8.11 Input Field
```
Height: 48dp
Background: colorBg3
Border: 1px colorBorder → 1px colorAccent on focus
Radius: radiusSm (12dp)
Padding: 12dp vertical, 14dp horizontal
Text: body style
Focus indicator: bottom accent line (2dp, scales from 0→1)
```

### 8.12 Bottom Navigation Bar
```
Height: 70dp (includes safe area)
Background: colorBg2 with top border colorBorder
5 items: Home · Calendar · FAB · Borrow · Settings

Active item: icon full opacity + label colorAccent
Inactive item: icon 40% opacity + label colorText3

FAB:
  Size: 52×52dp
  Background: colorAccent
  Icon: + (24sp, #0a0a0a)
  Elevation: shadow rgba(accent, 0.40)
  Offset: −20dp above nav baseline
  Hover: scale(1.1) + rotate(45deg)
```

### 8.13 Notification Card
```
┌──────────────────────────────────────────┐
│  [icon]  Netflix renews in 3 days  09:00 │
│          ₹649 will be deducted Mar 24    │
└──────────────────────────────────────────┘
Background: colorBg3
Border: colorBorder → colorBorder2 on hover
Radius: radiusSm
Icon wrap: 36×36dp, tinted bg, 10dp radius
```

---

## 9. Screen Designs

### 9.1 Home Screen

**Layout:**
```
StatusBar (system)
── 52dp ──
Greeting text (13sp, colorText2)
User name + emoji (22sp, w600)
── 20dp ──
Balance Card (full width)
── 16dp ──
Mini Cards Row (2-column grid, gap 10dp)
── 20dp ──
Section Header "Recent Transactions"  [View all →]
── 12dp ──
Transaction List (3 items visible, infinite scroll)
── 16dp ──
Bottom Nav
```

**Key interactions:**
- Pull-to-refresh: custom indicator with balance card shimmer
- Balance card tap → Wallet Detail screen (slide up)
- Transaction item tap → Transaction Detail bottom sheet
- Long press transaction → context menu (Edit / Delete / View bill)

### 9.2 Calendar Screen

**Layout:**
```
StatusBar
── 52dp ──
Month Title + Nav Arrows (← March 2026 →)
── 16dp ──
Legend Row (● Expense  ● Subscription  ● Income)
── 16dp ──
Day-of-week header row (M T W T F S S)
── 6dp ──
Calendar grid (7×5, aspect-ratio cells)
── 16dp ──
Selected date header "Today · 21 Mar"
── 12dp ──
Events list for selected date
── 16dp ──
Bottom Nav
```

**Calendar cell states:**
- Empty: number only
- Has events: number + 1–2 dots (max 2, expense takes priority)
- Today: accent filled circle
- Selected: accent border ring
- Other month: 25% opacity

**Interactions:**
- Tap day → animate selection, scroll event list to show that day
- Swipe left/right → change month (shared axis transition)
- Tap event → open transaction/subscription detail

### 9.3 Add Expense Screen

**Layout:**
```
Back button  "Add Expense"  (share button)
Title (20sp, w600)
Sub-text (12sp, colorText2)
── 24dp ──
Amount Input Card (large, centered)
── 16dp ──
Title field
── 12dp ──
Category label
Category horizontal scroll chips
── 12dp ──
Payment method label
Payment method grid (4 columns)
── 12dp ──
Note field (optional)
── 16dp ──
Bill image row: [Camera] [Gallery] [View/Remove if exists]
── 24dp ──
Primary Button "Save Expense"
```

**Amount input behavior:**
- Cursor blink on auto-focus
- Number pad shown (no keyboard)
- Accent bottom line animates in on focus
- Amount updates in real time

### 9.4 Subscription Screen

**Layout:**
```
"Subscriptions"   [+ Add →]
── 16dp ──
Monthly Burn Hero Card (total + ring chart)
── 16dp ──
Section: "Due This Week" (if any)
  [Red-tagged items sorted by date]
── 16dp ──
Section: "Active" (N subscriptions)
  Full subscription list
── 16dp ──
Section: "Trial" (if any)
── 16dp ──
Section: "Paused / Cancelled" (collapsed)
```

### 9.5 Borrow / Lend Screen

**Layout:**
```
"Borrow & Lend"
── 12dp ──
Summary row: [You're owed ₹X] [You owe ₹Y]
── 16dp ──
Search bar
── 12dp ──
Contact list sorted by absolute net balance
  Per contact: avatar + name + phone + net balance chip
── Bottom Nav ──
```

### 9.6 Analytics Screen

**Tabs:** Overview · Categories · Trends · Subscriptions

**Date range selector:** This week / This month / Last month / Custom (pill tabs, scrollable)

**Chart types used:**
- Line chart: wallet balance history (fl_chart LineChart)
- Bar chart: daily spending, monthly comparison
- Donut chart: spending by category (fl_chart PieChart with hole)

### 9.7 Settings Screen

**Sections:**
1. Profile (name, email, avatar)
2. Security (PIN, biometric, auto-lock timer)
3. Wallet (initial balance, low balance threshold)
4. Notifications (per-type toggles, quiet hours)
5. Appearance (dark / light / system)
6. Export & Data (download data, delete account)
7. About (version, privacy policy, terms)

### 9.8 Onboarding Screens (First Launch)

**Step 1 — Set PIN**
Large numpad, 6 circles showing progress, confirm step

**Step 2 — Biometric**
Device biometric prompt, skip option

**Step 3 — Initial Balance**
Large amount input, explanation text: "This is your current wallet balance. We'll track all changes from here.", PIN re-entry confirmation

**Step 4 — Feature Tour**
4 swipeable cards (Wallet, Expenses, Subscriptions, Borrow), each with simple illustration, "Get Started" CTA on last card

---

## 10. Navigation System

### 10.1 Bottom Navigation (5 items)
```
Home  |  Calendar  |  [FAB]  |  Borrow  |  Settings
```

### 10.2 Screen Transitions
| Transition | From → To |
|---|---|
| Shared axis Z (scale-fade) | All bottom nav switches |
| Slide up (bottom sheet) | Wallet detail, transaction detail, add expense |
| Slide right (push) | Any drill-down (category detail, contact detail) |
| Fade | Auth screens, onboarding steps |

### 10.3 Deep Link Routes (GoRouter)
```
/home
/calendar
/calendar/:date
/expenses
/expenses/add
/expenses/:id
/expenses/:id/edit
/subscriptions
/subscriptions/add
/subscriptions/:id
/borrow
/borrow/contacts/:id
/borrow/add
/analytics
/settings
/settings/security
/settings/wallet
/onboarding
```

---

## 11. Theme System (Dark / Light)

### 11.1 Theme Toggle
- Default: **system preference** (follow device dark/light)
- User can override in Settings → Appearance
- Stored in Hive: `themeMode` = `system | dark | light`
- No page reload needed — uses `ValueNotifier<ThemeMode>` at app root

### 11.2 Balance Card Inversion Rule
The balance card is the only component that **inverts** between themes:
- Dark mode: `colorAccent` (#c6f135) background, `#0a0a0a` text
- Light mode: `#0a0a0a` background, `#f0f0f0` text

This maintains the highest possible contrast and visual weight in both modes.

### 11.3 AccentColor in Light Mode
Light mode accent is a dark forest green (`#2a7a00`) instead of lime green (`#c6f135`). This ensures the accent is readable on white/light backgrounds (meets WCAG AA contrast ratio ≥ 4.5:1 for small text).

### 11.4 Flutter ThemeData
```dart
ThemeData darkTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: AppColors.darkBg,
  cardColor: AppColors.darkBg2,
  colorScheme: const ColorScheme.dark(
    primary: AppColors.darkAccent,
    error: AppColors.darkRed,
    surface: AppColors.darkBg2,
  ),
  textTheme: GoogleFonts.dmSansTextTheme(ThemeData.dark().textTheme),
);

ThemeData lightTheme = ThemeData(
  brightness: Brightness.light,
  scaffoldBackgroundColor: AppColors.lightBg,
  cardColor: AppColors.lightBg2,
  colorScheme: const ColorScheme.light(
    primary: AppColors.lightAccent,
    error: AppColors.lightRed,
    surface: AppColors.lightBg2,
  ),
  textTheme: GoogleFonts.dmSansTextTheme(ThemeData.light().textTheme),
);
```

---

## 12. Iconography

### 12.1 Icon System
- **System icons:** `Material Symbols` (Outlined weight) via `material_symbols_icons` package
- **Category icons:** Emoji (system, always up to date, no licensing issues)
- **Brand logos (subscriptions):** Fetched via Clearbit Logo API or hardcoded for top 20 apps

### 12.2 Icon Sizes
| Context | Size |
|---|---|
| Bottom nav | 22dp |
| List item icon (in 36dp container) | 16dp |
| Category chip icon | 14dp |
| FAB | 24dp |
| Settings row | 20dp |

### 12.3 Icon Containers
All icons in list items live inside a container:
- Size: 36×36dp
- Radius: 10dp
- Background: tinted (colorAccentDim / colorRedDim / colorBlueDim based on type)

---

## 13. Micro-interactions

| Element | Interaction | Behavior |
|---|---|---|
| Balance card | Tap | scale(1.01) + shadow appears, 150ms |
| Transaction row | Tap | translateX(+4dp), border → colorBorder2 |
| Subscription item | Tap | translateX(+4dp) |
| FAB | Tap | rotate(45deg), icon morphs + → × |
| Category chip | Select | border + bg color tween, 200ms |
| Payment method | Select | border + bg tween, 200ms |
| Toggle | Toggle | Knob slides, track color tween, 350ms spring |
| Calendar day | Tap | scale(0.9) → scale(1.0) bounce |
| Primary button | Tap | scale(0.97) → scale(1.0), 200ms |
| Primary button | Hover | translateY(−1dp) + shadow, 150ms |
| Input field | Focus | Bottom accent line scales from 0→1, 300ms |
| Amount input | Type | Number updates with subtle scale pulse |
| Nav item | Select | Icon opacity 40→100%, label color tween |

---

## 14. Ad Placement Rules

### Allowed placements (Google AdMob)
| Screen | Ad Type | Position |
|---|---|---|
| Analytics screen | Banner 320×50 | Bottom, above nav bar |
| Export screen | Banner 320×50 | Bottom |
| Expense History (full) | Banner 320×50 | Bottom |
| PDF export gate | Rewarded (full screen) | On "Download PDF" tap |
| Excel: data >3 months | Rewarded (full screen) | On export tap |
| Extra budget categories (>3) | Rewarded (full screen) | On "+ Add budget" tap |

### Strictly forbidden placements
- Home dashboard (any position)
- Add Expense screen (any position)
- PIN / biometric screens
- Onboarding flow
- Any loading state or skeleton screen
- Mid-scroll interstitials
- Auto-playing interstitials

### Ad UX rules
- Banner ads use `colorBg2` container background — never appear on raw `colorBg`
- A 1px `colorBorder` separator sits above all banner ads
- Rewarded ad failures → feature unlocks anyway (never hard block)
- No more than one banner per screen at any time

---

## 15. Flutter Implementation Notes

### 15.1 Package Dependencies (UI-specific)
```yaml
dependencies:
  google_fonts: ^6.1.0
  fl_chart: ^0.68.0
  flutter_animate: ^4.5.0    # For staggered animations
  shimmer: ^3.0.0             # Skeleton loading
  lottie: ^3.1.2              # Lottie animations (onboarding illustrations)
  cached_network_image: ^3.3.1
  image_picker: ^1.0.7
  google_mobile_ads: ^5.1.0
```

### 15.2 Animation with flutter_animate
```dart
// Staggered transaction list
ListView.builder(
  itemBuilder: (ctx, i) => TransactionItem(tx: transactions[i])
    .animate(delay: Duration(milliseconds: i * 80))
    .fadeIn(duration: 400.ms, curve: Curves.easeOut)
    .slideX(begin: 0.05, end: 0),
)

// Balance card entrance
BalanceCard()
  .animate()
  .fadeIn(delay: 200.ms, duration: 600.ms, curve: fluxCurve)
  .scale(begin: const Offset(0.97, 0.97))

// Balance amount count-up
AnimatedSwitcher(
  duration: 800.ms,
  child: Text(
    '₹${formatAmount(balance)}',
    key: ValueKey(balance),
    style: AppTypography.display,
  ),
)
```

### 15.3 Shared Axis Page Transition
```dart
// In GoRouter pageBuilder
GoRoute(
  path: '/expenses',
  pageBuilder: (ctx, state) => CustomTransitionPage(
    child: const ExpenseScreen(),
    transitionsBuilder: (ctx, animation, secondaryAnimation, child) {
      return SharedAxisTransition(
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        transitionType: SharedAxisTransitionType.scaled,
        child: child,
      );
    },
  ),
)
// Requires: animations: ^2.0.0 package
```

### 15.4 Responsive Text
```dart
// Balance amount auto-sizes for long values
AutoSizeText(
  '₹${formatAmount(balance)}',
  style: AppTypography.display,
  maxLines: 1,
  minFontSize: 24,
)
// Requires: auto_size_text: ^3.0.0
```

### 15.5 Theme-Aware Colors
```dart
// In any widget
final theme = Theme.of(context);
final isDark = theme.brightness == Brightness.dark;

final accentColor = isDark ? AppColors.darkAccent : AppColors.lightAccent;
final bgCard = isDark ? AppColors.darkBg2 : AppColors.lightBg2;
```

### 15.6 Screenshot Prevention
```dart
// In main.dart or security_service.dart
import 'package:flutter_windowmanager/flutter_windowmanager.dart';

// Enable on sensitive screens
await FlutterWindowManager.addFlags(FlutterWindowManager.FLAG_SECURE);

// Disable on normal screens
await FlutterWindowManager.clearFlags(FlutterWindowManager.FLAG_SECURE);
```

---

## Appendix: Inspiration Reference Summary

| Reference | What we took |
|---|---|
| PennyWise (Green/dark) | High-contrast accent card, mini stat cards, transaction row structure, bottom nav FAB, subscription list layout |
| Purple/gradient app | Contact avatar row for borrow screen, clean numpad for amount entry, analytics screen tab structure |
| Minimal black/white app | Overall minimal philosophy, calendar screen pattern, add expense form structure, bold amount typography |

**What we did differently:**
- Replaced gradient backgrounds with flat, single-tone dark surfaces
- Made the accent system strictly semantic (not aesthetic)
- Added dot indicators to calendar cells (not available in any reference)
- Introduced the left accent bar pattern on subscription items
- Used DM Sans + DM Mono pairing (not used in any reference)
- Made the balance card fully invertible between dark/light themes

---

*This document is the design source of truth for the Flux app. All Flutter widgets, colors, and animations must be implemented to match these specifications. Any deviations require a design review.*
