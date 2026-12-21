# Stacks for Android

Kotlin / Jetpack Compose port of the iOS Stacks app (`../ios`). Package `com.mpbunce.stacks`, minSdk 26.

## Build

Needs JDK 17 and the Android SDK (platform 34). From this folder:

```
gradle assembleDebug testDebugUnitTest
```

Set the SDK path in `local.properties` (`sdk.dir=...`, git-ignored). The debug APK lands in `app/build/outputs/apk/debug/`.

## What's ported

- Budgets (Expenses / Fun money / Savings) with limits that keep their history month by month, subcategories, repeating expenses, starter plans (50/30/20, Student, Hardcore Saver).
- Today screen: remaining, pace, month switcher, streak strip, "Should I buy it?" check (skipping a buy saves the money and counts toward Willpower).
- Savings game worked out from history: XP, levels, weekly streaks, 17 badges, 24 stickers, goals and debts with snowball/avalanche payoff, reward dialog (celebrated once).
- Activity search, stats (spending split, 6-month bars), CSV export (share sheet) and bank-CSV import (US/European dates and numbers, debit/credit columns).
- Currency choice with XP scaled per currency.
- Room database, everything local. 36 unit tests ported from the iOS test suite (game, rewards, plans, CSV, search, payoff).

## Not ported (yet)

The 11 visual styles, pixel-art mascots, home-screen widget, Siri / App Intents, CloudKit sync, budget-alert notifications, demo data and the share card. Android uses one clean look.
