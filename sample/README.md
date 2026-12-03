# Money in paise, exact splits, monthly budgets (sample module)

A small, dependency-free Dart module for the money maths a personal finance app needs.

Money stored as a `double` drifts: `0.1 + 0.2` is not `0.3`, and a total built from many entries ends up a fraction of
a paisa off. This module never uses `double` for money:

- **`Money` holds whole paise in an `int`.** `Money.parse` reads text such as `"₹1,23,456.78"` straight into paise,
  without going through a `double`, and rejects anything it would have to round (`"10.005"` is an error, not 10.01).
  `format()` writes it back with Indian digit grouping (1,23,456.78).
- **Splits always add back to the exact total.** `splitEvenly(₹100, 3)` is 33.34 + 33.33 + 33.33. `splitByWeights`
  splits by shares such as 2:1:1; the leftover paise go to the parts that lost the most in rounding (largest
  remainder), and a tie goes to the earlier part, so the result is the same every time.
- **Monthly category budgets.** `monthlyReport` adds up a month's entries per category, counts refunds, and marks
  each budget as on track, near the limit (80% by default) or over. Spend in categories without a budget is
  reported separately instead of being dropped.
- **No hidden clock.** The month to report is an argument, so tests never depend on today's date.

Written fresh for this showcase. It is not code from Protech Wallet.

## Use

```dart
import 'package:budget_split_sample/budget_split.dart';

final dinner = Money.parse('2,450');
final shares = splitEvenly(dinner, 3); // [₹816.67, ₹816.67, ₹816.66]

final report = monthlyReport(
  budgets: [CategoryBudget(category: 'Eating out', limit: Money.parse('1000'))],
  entries: [
    Entry(category: 'Eating out', amount: shares.first, date: DateTime(2026, 3, 14)),
  ],
  year: 2026,
  month: 3,
);
final line = report.lines.single;
print('${line.level} ${line.remaining}'); // BudgetLevel.nearLimit ₹183.33
```

## Test

Dart 3.8 or newer:

```bash
dart pub get
dart analyze
dart test
```

## Files

| File | What it is |
|---|---|
| `lib/budget_split.dart` | `Money`, `groupIndian`, `splitEvenly`, `splitByWeights`, `CategoryBudget`, `Entry`, `monthlyReport` |
| `test/budget_split_test.dart` | 67 tests: parsing and rejecting amounts, exact sums, formatting, even and weighted splits, overflow, budget levels at the exact thresholds, refunds, other months, unbudgeted spend |
| `pubspec.yaml` | Package definition; the only dependency is `test`, for development |
| `analysis_options.yaml` | Strict analyzer settings |
