# Premium Flutter Motion & UI/UX Overhaul Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Overhaul Kasirku Flutter POS with an Apple-inspired visual language, spring-based motion system, responsive native Android interactions, and optimized Drift database rendering.

**Architecture:** A modular design system in `lib/core/theme/` and centralized motion system in `lib/core/motion/`, combined with granular Riverpod state selectors, stable list item identity keys, and optimized rendering layers across all feature screens.

**Tech Stack:** Flutter 3.50+, Dart 3.14+, Riverpod 2.6+, Drift 2.31+, GoRouter 14.8+, flutter_animate 4.5+, FL Chart 1.3+.

**Spec:** User goal prompt for Premium Flutter Motion & UI/UX Overhaul.

## Global Constraints
- Preserve 100% of existing database schema and Drift table definitions (`lib/data/db/tables/*`).
- Preserve all existing financial math (integer Rupiah in `lib/core/money.dart`) and quantity math (integer thousandths in `lib/core/qty.dart`).
- Preserve all existing business logic, repository methods, and test assertions.
- Do not introduce external heavy graphic runtimes (Rive/Lottie) when Flutter native animation APIs or `flutter_animate` suffice.
- Zero `flutter analyze` warnings or errors.
- Target stable 60 FPS on low/mid Android devices and 120 FPS on high-refresh Android displays.

## Review Focus
1. Rapid taps on product cards: verify spring animations do not duplicate cart entries or skip frames.
2. Bottom sheet drag gestures: ensure dismissal behaves smoothly without keyboard flicker or constraint errors.
3. Rapid text scaling (up to 1.3x): verify no `RenderFlex` overflows on price labels, badges, or buttons.
4. Stream emissions during search: ensure text cursor focus and state are maintained without full widget unmounting.
5. Empty states and loading transitions: ensure shimmer skeleton renders cleanly without layout pops.

---

### Task 1: Design System Core Tokens (Colors, Typography, Radii, Shadows)

**Files:**
- Create: `kasir_app/lib/core/theme/app_colors.dart`
- Create: `kasir_app/lib/core/theme/app_typography.dart`
- Create: `kasir_app/lib/core/theme/app_radii.dart`
- Create: `kasir_app/lib/core/theme/app_shadows.dart`
- Modify: `kasir_app/lib/core/theme.dart`
- Test: `kasir_app/test/theme_test.dart`

**Interfaces:**
- Produces: `AppColors`, `AppTypography`, `AppRadii`, `AppShadows`, updated `appThemeLight` and `appThemeDark`.

- [ ] **Step 1: Write tests for new design system tokens**
- [ ] **Step 2: Implement `app_colors.dart`, `app_typography.dart`, `app_radii.dart`, and `app_shadows.dart`**
- [ ] **Step 3: Update `theme.dart` to integrate tokens into `ThemeData` for Light and Dark modes**
- [ ] **Step 4: Run `flutter test test/theme_test.dart` to verify pass**

---

### Task 2: Centralized Motion System (Motion Tokens, Spring Physics & Haptics)

**Files:**
- Create: `kasir_app/lib/core/motion/motion_tokens.dart`
- Create: `kasir_app/lib/core/motion/spring_button.dart`
- Create: `kasir_app/lib/core/motion/bouncy_card.dart`
- Create: `kasir_app/lib/core/motion/animated_counter.dart`
- Create: `kasir_app/lib/core/motion/shimmer_skeleton.dart`
- Create: `kasir_app/lib/core/motion/page_transitions.dart`
- Test: `kasir_app/test/motion_system_test.dart`

**Interfaces:**
- Produces: `MotionTokens`, `SpringButton`, `BouncyCard`, `AnimatedCounter`, `ShimmerSkeleton`, `CupertinoSlidePageRoute`.

- [ ] **Step 1: Write tests for motion widgets**
- [ ] **Step 2: Implement `motion_tokens.dart` and spring physics curves**
- [ ] **Step 3: Implement `spring_button.dart`, `bouncy_card.dart`, `animated_counter.dart`, and `shimmer_skeleton.dart`**
- [ ] **Step 4: Implement `page_transitions.dart` for smooth page sliding and pop gestures**
- [ ] **Step 5: Run tests and verify zero warnings**

---

### Task 3: Navigation Shell & Shell Transitions Overhaul

**Files:**
- Modify: `kasir_app/lib/core/router.dart`
- Test: `kasir_app/test/navigation_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `MotionTokens`, `page_transitions.dart`.

- [ ] **Step 1: Update `ScaffoldWithNavBar` with frosted translucent glass background, animated destination indicators, and spring icon scales**
- [ ] **Step 2: Update route transitions across all branches and subroutes**
- [ ] **Step 3: Run `flutter test test/navigation_test.dart` to verify tab switching and routing**

---

### Task 4: POS Screen & Cart Sheet Motion & UI Overhaul

**Files:**
- Modify: `kasir_app/lib/features/pos/pos_screen.dart`
- Modify: `kasir_app/lib/features/pos/cart_sheet.dart`
- Modify: `kasir_app/lib/features/pos/barcode_scanner_dialog.dart`
- Test: `kasir_app/test/pos_ui_test.dart`

**Interfaces:**
- Consumes: `BouncyCard`, `SpringButton`, `AnimatedCounter`, `ShimmerSkeleton`.

- [ ] **Step 1: Refactor POS product card into `BouncyCard` with squircle avatar, clean price typography, and animated cart count badge**
- [ ] **Step 2: Add staggered entrance animation for product grid and category selector**
- [ ] **Step 3: Refactor floating bottom cart bar with slide/scale entrance, animated price counter, and spring "BAYAR" action**
- [ ] **Step 4: Refactor `CartSheet` with squircle top sheet, fluid quantity steppers with haptic feedback, and animated item dismissals**
- [ ] **Step 5: Run `flutter test test/pos_ui_test.dart` and verify all tests pass**

---

### Task 5: Checkout, Payment & Success Flow Overhaul

**Files:**
- Modify: `kasir_app/lib/features/pos/payment_screen.dart`
- Modify: `kasir_app/lib/features/pos/success_screen.dart`
- Test: `kasir_app/test/checkout_test.dart`

**Interfaces:**
- Consumes: `SpringButton`, `BouncyCard`, `AppColors`, `AppTypography`.

- [ ] **Step 1: Upgrade Payment method selector to iOS style segmented cards with spring tap**
- [ ] **Step 2: Style quick cash denomination buttons with tactile spring response**
- [ ] **Step 3: Overhaul `SuccessScreen` with animated checkmark scale/bounce, receipt card presentation, and spring action buttons**
- [ ] **Step 4: Run `flutter test test/checkout_test.dart` and verify pass**

---

### Task 6: Products & Inventory Management Overhaul

**Files:**
- Modify: `kasir_app/lib/features/products/products_screen.dart`
- Modify: `kasir_app/lib/features/products/product_form_screen.dart`
- Modify: `kasir_app/lib/features/products/category_management_dialog.dart`
- Test: `kasir_app/test/products_ui_test.dart`

**Interfaces:**
- Consumes: `BouncyCard`, `SpringButton`, `ShimmerSkeleton`, `AppRadii`.

- [ ] **Step 1: Upgrade product list tiles with stable `ValueKey(product.id)`, squircle avatars, and elegant stock status pills**
- [ ] **Step 2: Integrate shimmering skeleton loader when products are streaming**
- [ ] **Step 3: Refine `ProductFormScreen` with grouped card sections and spring submission button**
- [ ] **Step 4: Run `flutter test test/products_ui_test.dart` to verify pass**

---

### Task 7: Transactions & Receipts Screen Overhaul

**Files:**
- Modify: `kasir_app/lib/features/transactions/transactions_screen.dart`
- Modify: `kasir_app/lib/features/transactions/transaction_detail_dialog.dart`
- Test: `kasir_app/test/transactions_history_test.dart`
- Test: `kasir_app/test/receipt_test.dart`

**Interfaces:**
- Consumes: `BouncyCard`, `SpringButton`, `AppColors`, `AppTypography`.

- [ ] **Step 1: Enhance transaction list tiles with subtle elevation, date grouping, and color-coded status chips**
- [ ] **Step 2: Polish `TransactionDetailDialog` with clean receipt aesthetics, itemized list, and thermal print trigger**
- [ ] **Step 3: Run transaction and receipt tests to verify zero regressions**

---

### Task 8: Reports, Analytics & "More" Screens Overhaul

**Files:**
- Modify: `kasir_app/lib/features/reports/reports_screen.dart`
- Modify: `kasir_app/lib/features/more/more_screen.dart`
- Modify: `kasir_app/lib/features/customers/customers_screen.dart`
- Modify: `kasir_app/lib/features/expenses/expenses_screen.dart`
- Modify: `kasir_app/lib/features/settings/store_settings_screen.dart`
- Modify: `kasir_app/lib/features/backup/backup_screen.dart`
- Modify: `kasir_app/lib/features/onboarding/onboarding_screen.dart`
- Test: `kasir_app/test/reports_test.dart`
- Test: `kasir_app/test/customers_test.dart`
- Test: `kasir_app/test/expenses_test.dart`
- Test: `kasir_app/test/onboarding_test.dart`

**Interfaces:**
- Consumes: `BouncyCard`, `SpringButton`, `AppColors`, `AppTypography`.

- [ ] **Step 1: Polish Reports KPI cards with subtle gradient accents, animated counter values, and refined period selector**
- [ ] **Step 2: Upgrade `MoreScreen` and settings to Apple grouped list styling with rounded container insets and colored leading glyphs**
- [ ] **Step 3: Polish Customers, Expenses, Backup, and Onboarding screens with consistent design and motion components**
- [ ] **Step 4: Run all corresponding feature tests**

---

### Task 9: Performance Optimization, Full Verification & QA Report

**Files:**
- Verify: Full codebase in `kasir_app/lib/`
- Run: `flutter analyze`
- Run: `flutter test`
- Generate: QA & Performance Validation Report Artifact

- [ ] **Step 1: Optimize widget rebuilds with `const` constructors and `RepaintBoundary` wrappers on animated subtrees**
- [ ] **Step 2: Run `flutter analyze` and fix any lint or type warnings**
- [ ] **Step 3: Run full test suite (`flutter test`) and ensure all 124+ tests pass**
- [ ] **Step 4: Document before/after performance, motion tokens, and architecture in final report**
