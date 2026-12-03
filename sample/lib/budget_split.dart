/// Money-safe helpers for a personal finance app:
///
/// - [Money]: an amount in whole minor units (paise for rupees), parsed from
///   text without ever going through a `double`, and formatted with Indian
///   digit grouping (1,23,456.78).
/// - [splitEvenly] and [splitByWeights]: split an amount into parts that
///   always add back to the exact total, with the leftover paise handed out
///   by a fixed, documented rule.
/// - [monthlyReport]: spend per category against a monthly budget, with an
///   on-track / near-limit / over level for each line.
///
/// Pure Dart, no dependencies, no hidden clock: every function takes what it
/// needs as arguments, so it is easy to test.
library;

/// An amount of money in whole minor units (1 rupee = 100 paise).
///
/// Sums of `double` drift (0.1 + 0.2 != 0.3). Sums of `int` paise do not,
/// so every calculation here stays in [minor] and only [format] adds the
/// decimal point back.
final class Money implements Comparable<Money> {
  /// Creates an amount from whole minor units, e.g. `Money(12050)` is 120.50.
  const Money(this.minor);

  /// Whole minor units (paise). Negative means money going the other way.
  final int minor;

  /// Zero.
  static const zero = Money(0);

  /// The largest number of whole-unit digits [parse] accepts. Keeps every
  /// amount far inside the range of a 64-bit `int`, even after sums.
  static const maxWholeDigits = 13;

  static final _plain = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$');

  /// Parses text such as `"1234"`, `"1,234.5"`, `"-12.05"` or `"₹1,23,456.78"`.
  ///
  /// Accepts an optional leading `-`, an optional `₹` sign, surrounding spaces,
  /// commas in the whole part, and at most two decimal places. Throws a
  /// [FormatException] for anything else, including empty text, three or more
  /// decimal places and more than [maxWholeDigits] whole digits. It never
  /// rounds: `"10.005"` is rejected, not turned into 10.01.
  factory Money.parse(String text) {
    var s = text.trim();
    var negative = false;
    if (s.startsWith('-')) {
      negative = true;
      s = s.substring(1).trimLeft();
    }
    if (s.startsWith('₹')) s = s.substring(1).trimLeft();
    final dot = s.indexOf('.');
    final whole = (dot == -1 ? s : s.substring(0, dot)).replaceAll(',', '');
    final fraction = dot == -1 ? null : s.substring(dot + 1);
    if (fraction != null && fraction.contains(',')) {
      throw FormatException(
        'Commas are not allowed after the decimal point',
        text,
      );
    }
    final cleaned = fraction == null ? whole : '$whole.$fraction';
    final match = _plain.firstMatch(cleaned);
    if (match == null) {
      throw FormatException(
        'Not an amount with at most 2 decimal places',
        text,
      );
    }
    final digits = match.group(1)!.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.length > maxWholeDigits) {
      throw FormatException('Amount is too large', text);
    }
    final paise = (match.group(2) ?? '').padRight(2, '0');
    final minor = int.parse(digits) * 100 + int.parse(paise);
    return Money(negative ? -minor : minor);
  }

  /// True when the amount is below zero.
  bool get isNegative => minor < 0;

  /// The absolute amount.
  Money abs() => Money(minor.abs());

  Money operator +(Money other) => Money(minor + other.minor);
  Money operator -(Money other) => Money(minor - other.minor);
  Money operator -() => Money(-minor);
  bool operator <(Money other) => minor < other.minor;
  bool operator <=(Money other) => minor <= other.minor;
  bool operator >(Money other) => minor > other.minor;
  bool operator >=(Money other) => minor >= other.minor;

  @override
  int compareTo(Money other) => minor.compareTo(other.minor);

  @override
  bool operator ==(Object other) => other is Money && other.minor == minor;

  @override
  int get hashCode => minor.hashCode;

  /// Formats with Indian digit grouping and two decimals:
  /// `Money(12345678).format()` is `"₹1,23,456.78"`, a negative amount is
  /// `"-₹12.05"`. Pass `symbol: ''` for the number alone.
  String format({String symbol = '₹'}) {
    final abs = minor.abs();
    final whole = (abs ~/ 100).toString();
    final paise = (abs % 100).toString().padLeft(2, '0');
    return '${minor < 0 ? '-' : ''}$symbol${groupIndian(whole)}.$paise';
  }

  @override
  String toString() => format();
}

/// Groups a string of digits the Indian way: the last three digits, then
/// pairs (`"12345678"` becomes `"1,23,45,678"`).
String groupIndian(String digits) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final pairs = <String>[];
  while (rest.length > 2) {
    pairs.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  return [rest, ...pairs, last3].join(',');
}

/// Splits [total] into [parts] amounts that add up to exactly [total].
///
/// Every part gets `total ~/ parts`; the leftover paise go one each to the
/// first parts in the list. So 100.00 split 3 ways is 33.34, 33.33, 33.33.
/// A negative total is split the same way and every part is negative.
///
/// Throws an [ArgumentError] when [parts] is less than 1.
List<Money> splitEvenly(Money total, int parts) {
  if (parts < 1) {
    throw ArgumentError.value(parts, 'parts', 'must be at least 1');
  }
  return splitByWeights(total, List<int>.filled(parts, 1));
}

/// Splits [total] in proportion to [weights], for example shares 2:1:1, and
/// the parts add up to exactly [total].
///
/// Each part first gets the rounded-down share. The paise left over go one
/// each to the parts that lost the most in rounding (largest remainder);
/// a tie goes to the earlier part. A zero weight always gets zero. A negative
/// total is split the same way and every part is negative or zero.
///
/// Throws an [ArgumentError] when [weights] is empty, has a negative weight,
/// or adds up to zero.
List<Money> splitByWeights(Money total, List<int> weights) {
  if (weights.isEmpty) {
    throw ArgumentError.value(weights, 'weights', 'must not be empty');
  }
  if (weights.any((w) => w < 0)) {
    throw ArgumentError.value(weights, 'weights', 'must not be negative');
  }
  final weightSum = weights.fold<int>(0, (a, b) => a + b);
  if (weightSum == 0) {
    throw ArgumentError.value(weights, 'weights', 'must not all be zero');
  }

  final sign = total.isNegative ? -1 : 1;
  // BigInt for the products, so a large total times a large weight cannot
  // overflow before the division.
  final amount = BigInt.from(total.minor.abs());
  final sum = BigInt.from(weightSum);

  final shares = <int>[];
  final remainders = <BigInt>[];
  var given = 0;
  for (final w in weights) {
    final product = amount * BigInt.from(w);
    final share = (product ~/ sum).toInt();
    shares.add(share);
    remainders.add(product.remainder(sum));
    given += share;
  }

  var leftover = total.minor.abs() - given; // always < weights.length
  final order = List<int>.generate(weights.length, (i) => i)
    ..sort((a, b) {
      final byRemainder = remainders[b].compareTo(remainders[a]);
      return byRemainder != 0 ? byRemainder : a.compareTo(b);
    });
  for (final i in order) {
    if (leftover == 0) break;
    shares[i] += 1;
    leftover -= 1;
  }

  return [for (final s in shares) Money(sign * s)];
}

/// One spending entry. A positive [amount] is money spent; a negative amount
/// is a refund and lowers the category's spend.
final class Entry {
  const Entry({
    required this.category,
    required this.amount,
    required this.date,
  });

  final String category;
  final Money amount;

  /// The day the money was spent, in the user's own time zone. Only its year
  /// and month are used.
  final DateTime date;
}

/// A monthly spending limit for one category.
final class CategoryBudget {
  /// Throws an [ArgumentError] when [limit] is negative or [category] is blank.
  CategoryBudget({required this.category, required this.limit}) {
    if (category.trim().isEmpty) {
      throw ArgumentError.value(category, 'category', 'must not be blank');
    }
    if (limit.isNegative) {
      throw ArgumentError.value(limit, 'limit', 'must not be negative');
    }
  }

  final String category;
  final Money limit;
}

/// Where a category stands against its budget.
enum BudgetLevel {
  /// Below the near-limit threshold.
  onTrack,

  /// At or above the threshold (80% by default), up to and including the
  /// limit itself.
  nearLimit,

  /// Spent more than the limit.
  over,
}

/// One category's line in a [BudgetReport].
final class BudgetLine {
  const BudgetLine({
    required this.category,
    required this.limit,
    required this.spent,
    required this.level,
    required this.usedBasisPoints,
  });

  final String category;
  final Money limit;

  /// Spend minus refunds in the month. Can be negative after a large refund.
  final Money spent;
  final BudgetLevel level;

  /// Share of the limit used, in basis points (10000 = 100%), rounded toward
  /// zero. Null when the limit is zero.
  final int? usedBasisPoints;

  /// What is left to spend; negative when over the limit.
  Money get remaining => limit - spent;
}

/// The result of [monthlyReport].
final class BudgetReport {
  const BudgetReport({required this.lines, required this.unbudgeted});

  /// One line per budget, in the order the budgets were given.
  final List<BudgetLine> lines;

  /// Net spend in the month in categories that have no budget.
  final Money unbudgeted;

  /// Sum of all limits.
  Money get totalLimit => lines.fold(Money.zero, (a, l) => a + l.limit);

  /// Sum of spend in budgeted categories.
  Money get totalSpent => lines.fold(Money.zero, (a, l) => a + l.spent);
}

/// Adds up [entries] for [year] and [month] (1-12) per category and compares
/// each total with its budget.
///
/// A line is [BudgetLevel.over] when spent is above the limit, and
/// [BudgetLevel.nearLimit] when spent is at least [nearLimitBasisPoints] of
/// the limit (8000 = 80%). With a zero limit, any spend above zero is over.
/// Entries in other months are ignored; entries in categories without a
/// budget are added to [BudgetReport.unbudgeted].
///
/// Throws an [ArgumentError] for a month outside 1-12, a threshold outside
/// 1-10000, or two budgets for the same category.
BudgetReport monthlyReport({
  required List<CategoryBudget> budgets,
  required Iterable<Entry> entries,
  required int year,
  required int month,
  int nearLimitBasisPoints = 8000,
}) {
  if (month < 1 || month > 12) {
    throw ArgumentError.value(month, 'month', 'must be 1-12');
  }
  if (nearLimitBasisPoints < 1 || nearLimitBasisPoints > 10000) {
    throw ArgumentError.value(
      nearLimitBasisPoints,
      'nearLimitBasisPoints',
      'must be 1-10000',
    );
  }
  final seen = <String>{};
  for (final b in budgets) {
    if (!seen.add(b.category)) {
      throw ArgumentError.value(b.category, 'budgets', 'duplicate category');
    }
  }

  final spentBy = <String, int>{};
  var unbudgeted = 0;
  for (final e in entries) {
    if (e.date.year != year || e.date.month != month) continue;
    if (seen.contains(e.category)) {
      spentBy[e.category] = (spentBy[e.category] ?? 0) + e.amount.minor;
    } else {
      unbudgeted += e.amount.minor;
    }
  }

  final lines = <BudgetLine>[];
  for (final b in budgets) {
    final spent = spentBy[b.category] ?? 0;
    final limit = b.limit.minor;
    final BudgetLevel level;
    if (spent > limit) {
      level = BudgetLevel.over;
    } else if (limit > 0 &&
        BigInt.from(spent) * BigInt.from(10000) >=
            BigInt.from(limit) * BigInt.from(nearLimitBasisPoints)) {
      level = BudgetLevel.nearLimit;
    } else {
      level = BudgetLevel.onTrack;
    }
    final used = limit == 0
        ? null
        : (BigInt.from(spent) * BigInt.from(10000) ~/ BigInt.from(limit))
              .toInt();
    lines.add(
      BudgetLine(
        category: b.category,
        limit: b.limit,
        spent: Money(spent),
        level: level,
        usedBasisPoints: used,
      ),
    );
  }
  return BudgetReport(lines: lines, unbudgeted: Money(unbudgeted));
}
