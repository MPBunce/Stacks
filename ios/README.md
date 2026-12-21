# Stacks: Budgeting & Expenses

A budgeting app that turns saving money into a game, built with SwiftUI and SwiftData.

![Stacks](marketing/search-result-1920x1280.png)

- Enter your monthly take-home pay and Stacks splits it into bills, fun money and savings budgets
- Log spending and saves; Today shows what's left to spend this month and how you're pacing
- Saves earn XP, levels, a weekly save streak, badges and stickers, and move you toward savings goals
- Debts to pay down, recurring expenses, and "Should I buy it?" to see a purchase's effect first
- Stats: savings rate, saved vs spent over 6 months, spending by day and by budget
- 11 styles (Pixel, Clean, Playful, Bakery, Ledger, Receipt, Terminal, Brutalist, Garden, High roller, Y2K)
- Home Screen widget, Siri and Shortcuts ("Log an expense"), and budget alerts
- iCloud sync through your private CloudKit database; import bank CSVs and export to CSV

No account, backend, analytics or ads. Data stays on your devices and in your own iCloud.

## Building

Requires Xcode 26 and iOS 17+. Open `Stacks.xcodeproj` and run the `Stacks` scheme.

Builds made without signing (`CODE_SIGNING_ALLOWED=NO`) have no iCloud entitlement, so they keep data on
the device instead of syncing; tests always use an in-memory store.

Debug launch settings for screenshots: `STACKS_STYLE=<style>` picks the style and `STACKS_DEMO=1` fills an empty store
with sample spending and starts on the current month.

## Releasing

- Marketing images (search result, header) are rendered from the HTML in [`marketing/`](marketing/)
- App Review notes: [`APP_REVIEW_NOTES.md`](APP_REVIEW_NOTES.md)
- Privacy policy: [`PRIVACY.md`](PRIVACY.md)
