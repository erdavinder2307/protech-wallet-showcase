<p align="center">
  <img src="docs/media/banner.jpg" alt="Protech Wallet: accounts, investments and bank statements in one place" width="100%">
</p>

# Protech Wallet

<p>
  <img alt="Status" src="https://img.shields.io/badge/Status-not_yet_released-6B7280">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white">
  <img alt="Firebase" src="https://img.shields.io/badge/Firebase-DD2C00?logo=firebase&logoColor=white">
</p>

A personal money book for India: your accounts, investments and bank statements in one place, with statements
imported from a file you pick.

Made by Solidev Electrosoft, a small product studio in India: https://solidevelectrosoft.com

> This repository is a showcase. The product code is private. Here you will find what the product does,
> how it is built, how our team works, and one small open-source sample module.

## Status

**In development. Not yet available in the App Store or any other store.**
It is a record book only: it does not hold, move or pay money.

## What it does

Based on the product source, November 2026. This describes the development version.

**Accounts and entries**

- **Account types**: cash, bank account, digital wallet, credit card, investments, and property and other assets.
- **Expense, income and transfer** entries, with categories for expenses and income.
- **Balances you cannot get out of sync**: every account balance is worked out from its entries, never typed in
  and stored. Sums are kept in whole paise, so they never drift.
- **Credit cards as debt**: spending on a card adds to what you owe; paying the bill clears it.
- **Locked accounts**: mark money you cannot use soon (for example a provident fund or a fixed deposit); the app
  suggests it from the account name.

**Your numbers**

- **Three headline numbers on the dashboard**: net worth, *usable money* (cash, bank and unlocked investments,
  minus card dues and your emergency reserve) and net worth including property and other assets.
- **Emergency reserve** you set in Settings, kept out of usable money.

**Investments**

- **Holdings** in an investment or asset account: mutual funds (search by fund name), Indian stocks and ETFs,
  gold (24k and 22k) and anything else at a value you enter.
- **Buy, sell and update value** entries per holding.
- **Mutual funds valued automatically** each day from the public NAV list; other holdings are shown at cost or at
  your own value, and an old price is labelled with its date.

**Bank statement import**

- **CSV and Excel import**: pick the date, description and amount columns (or separate money-in and money-out
  columns) and the date format.
- **Saved column templates**, so the next statement from the same bank maps in one tap.
- **Review before anything is saved**: imported rows wait in a queue; you approve or reject each one.

**Account**

- **Email sign-up and sign-in**, with a "Forgot password?" reset link.

## Architecture

```mermaid
flowchart LR
    subgraph Phone
        APP["Mobile app<br/>Flutter, Riverpod"]
        FILE["Bank statement file<br/>CSV / Excel (picked by the user)"]
    end

    subgraph Cloud["Cloud backend"]
        AUTH["Authentication<br/>email and password"]
        FS[("Document database")]
    end

    subgraph Scheduled["Scheduled job (CI runner, daily)"]
        JOB["Price job<br/>Node.js"]
    end

    NAV["Public mutual-fund<br/>NAV list"]

    FILE --> APP
    APP --> AUTH
    APP <--> FS
    NAV --> JOB
    JOB -- "writes shared prices" --> FS
```

Design rules that run through the code:

- **Balances are derived, never stored.** Every balance and net-worth figure is computed from the entries, so no
  stored total can drift out of step with them.
- **Money is whole paise.** Sums are done in integers and turned into rupees only for display. The
  [sample module](sample/) shows the same idea.
- **Nothing imported is saved without review.** Statement rows go to a queue first.
- **Prices only from sources whose terms allow it.** Each price source's terms of use are checked and recorded
  before the job may use it; sources that do not allow it stay switched off.

## Tech stack

| Layer | Technology |
|---|---|
| Mobile | Flutter |
| Mobile | Dart SDK |
| Mobile | flutter_riverpod (state) |
| Mobile | file_picker, csv, excel (statement import) |
| Mobile | intl (Indian number formats), url_launcher |
| Backend | Firebase Auth, Cloud Firestore (FlutterFire) |
| Price job | Node.js, firebase-admin |
| Tests | flutter_test, fake_cloud_firestore (app); Node test runner (price job) |
| CI | GitHub Actions: app tests on pull requests; daily scheduled price job |

## How we build

Protech Wallet is built by Solidev Electrosoft with an AI-assisted team. Each team member is an AI with one role:

- **Asha**, AI project manager
- **Arjun**, AI developer: picks up a ticket and opens a draft pull request
- **Kabir**, AI pull request reviewer
- **Meera**, AI tester
- **Naina**, AI growth lead

A person, Davinder, approves and merges every change. Nothing reaches production without that approval.

Team activity: https://github.com/erdavinder2307/ai-team-stats

## Sample module

[`sample/`](sample/) holds one small, self-contained Dart module: **money in paise, exact splits and monthly
category budgets**. Amounts are parsed from text straight into whole paise (never through a `double`), splits always
add back to the exact total with a fixed rule for the leftover paise, and a monthly report marks each category budget
as on track, near the limit or over. 67 unit tests. Written fresh for this showcase; it is not product code.

```bash
cd sample
dart pub get
dart test
```

## License

The code in `sample/` is released under the [MIT License](LICENSE).
Protech Wallet itself, its name, design and source code, is proprietary to Solidev Electrosoft and is not covered by
this license.
