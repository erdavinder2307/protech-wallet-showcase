import 'package:budget_split_sample/budget_split.dart';
import 'package:test/test.dart';

Money m(String text) => Money.parse(text);

Entry spend(
  String category,
  String amount,
  int year,
  int month, [
  int day = 10,
]) => Entry(
  category: category,
  amount: m(amount),
  date: DateTime(year, month, day),
);

void main() {
  group('Money.parse', () {
    test('whole rupees', () => expect(m('1234').minor, 123400));
    test(
      'one decimal place means tens of paise',
      () => expect(m('12.5').minor, 1250),
    );
    test('two decimal places', () => expect(m('12.05').minor, 1205));
    test(
      'Indian grouping with commas',
      () => expect(m('1,23,456.78').minor, 12345678),
    );
    test(
      'Western grouping with commas',
      () => expect(m('123,456.78').minor, 12345678),
    );
    test(
      'rupee sign and spaces',
      () => expect(m('  ₹ 1,000.00 ').minor, 100000),
    );
    test('negative amount', () => expect(m('-12.05').minor, -1205));
    test('negative with rupee sign', () => expect(m('-₹500').minor, -50000));
    test('leading zeros', () => expect(m('007.10').minor, 710));
    test('zero', () => expect(m('0').minor, 0));
    test('minus zero is zero', () => expect(m('-0.00'), Money.zero));

    test('never goes through double: 0.1 + 0.2 is exactly 0.3', () {
      expect(m('0.1') + m('0.2'), m('0.3'));
    });

    test('largest accepted amount', () {
      expect(m('9999999999999.99').minor, 999999999999999);
    });

    for (final bad in [
      '',
      '   ',
      '-',
      '₹',
      '.',
      '.5',
      '12.',
      '10.005',
      '1.2.3',
      'abc',
      '12a',
      '1e5',
      '+5',
      '--5',
      '₹-5',
      '1,000.0,0',
      '10000000000000',
    ]) {
      test('rejects "$bad"', () {
        expect(() => Money.parse(bad), throwsFormatException);
      });
    }
  });

  group('Money arithmetic and format', () {
    test('add, subtract, negate', () {
      expect(m('100.10') + m('200.20') - m('300.30'), Money.zero);
      expect(-m('5'), m('-5'));
      expect(m('-5').abs(), m('5'));
    });

    test('comparisons', () {
      expect(m('1') < m('2'), isTrue);
      expect(m('2') <= m('2'), isTrue);
      expect(m('3') > m('2'), isTrue);
      expect(m('2') >= m('3'), isFalse);
      expect([m('3'), m('-1'), m('2')]..sort(), [m('-1'), m('2'), m('3')]);
    });

    test('equal amounts are equal and hash the same', () {
      expect(const Money(500), m('5'));
      expect(const Money(500).hashCode, m('5').hashCode);
      expect(m('5') == m('5.01'), isFalse);
    });

    test('formats with Indian grouping', () {
      expect(const Money(0).format(), '₹0.00');
      expect(const Money(5).format(), '₹0.05');
      expect(const Money(99999).format(), '₹999.99');
      expect(const Money(100000).format(), '₹1,000.00');
      expect(const Money(12345678).format(), '₹1,23,456.78');
      expect(const Money(1000000000).format(), '₹1,00,00,000.00');
    });

    test('formats negatives and custom symbols', () {
      expect(m('-12.05').format(), '-₹12.05');
      expect(m('1500').format(symbol: ''), '1,500.00');
      expect(m('1500').format(symbol: 'Rs '), 'Rs 1,500.00');
      expect(m('1500').toString(), '₹1,500.00');
    });

    test('format and parse round-trip', () {
      for (final minor in [0, 1, 99, 100, 123456, -98765, 999999999999999]) {
        expect(Money.parse(Money(minor).format()).minor, minor);
      }
    });

    test('groupIndian', () {
      expect(groupIndian('1'), '1');
      expect(groupIndian('123'), '123');
      expect(groupIndian('1234'), '1,234');
      expect(groupIndian('12345'), '12,345');
      expect(groupIndian('123456'), '1,23,456');
      expect(groupIndian('12345678'), '1,23,45,678');
    });
  });

  group('splitEvenly', () {
    test('100.00 in 3 parts: the first part gets the extra paisa', () {
      expect(splitEvenly(m('100'), 3), [m('33.34'), m('33.33'), m('33.33')]);
    });

    test('exact split has no leftovers', () {
      expect(splitEvenly(m('90'), 3), [m('30'), m('30'), m('30')]);
    });

    test('fewer paise than parts', () {
      expect(splitEvenly(const Money(2), 4), [
        const Money(1),
        const Money(1),
        Money.zero,
        Money.zero,
      ]);
    });

    test('one part is the whole amount', () {
      expect(splitEvenly(m('12.34'), 1), [m('12.34')]);
    });

    test('negative total gives negative parts', () {
      expect(splitEvenly(m('-100'), 3), [
        m('-33.34'),
        m('-33.33'),
        m('-33.33'),
      ]);
    });

    test('parts always add back to the total', () {
      for (final minor in [0, 1, 7, 100, 9999, 123457, -50001]) {
        for (var parts = 1; parts <= 9; parts++) {
          final split = splitEvenly(Money(minor), parts);
          expect(split, hasLength(parts));
          expect(split.fold(Money.zero, (a, b) => a + b), Money(minor));
          final values = split.map((s) => s.minor);
          expect(
            values.reduce((a, b) => a > b ? a : b) -
                values.reduce((a, b) => a < b ? a : b),
            lessThanOrEqualTo(1),
          );
        }
      }
    });

    test('rejects zero or negative parts', () {
      expect(() => splitEvenly(m('10'), 0), throwsArgumentError);
      expect(() => splitEvenly(m('10'), -2), throwsArgumentError);
    });
  });

  group('splitByWeights', () {
    test('2:1:1 split of 1,000.00', () {
      expect(splitByWeights(m('1000'), [2, 1, 1]), [
        m('500'),
        m('250'),
        m('250'),
      ]);
    });

    test('leftover paise go to the largest remainders', () {
      // 10.00 by 1:1:1:3 -> exact shares 1.6666, 1.6666, 1.6666, 5.0
      expect(splitByWeights(m('10'), [1, 1, 1, 3]), [
        m('1.67'),
        m('1.67'),
        m('1.66'),
        m('5'),
      ]);
    });

    test('largest remainder wins over list order', () {
      // 1.00 by 1:2 -> 33.33 and 66.66 paise; the second has the larger remainder.
      expect(splitByWeights(m('1'), [1, 2]), [
        const Money(33),
        const Money(67),
      ]);
    });

    test('ties go to the earlier part', () {
      expect(splitByWeights(const Money(1), [1, 1]), [
        const Money(1),
        Money.zero,
      ]);
    });

    test('a zero weight always gets zero', () {
      expect(splitByWeights(const Money(101), [0, 1, 1]), [
        Money.zero,
        const Money(51),
        const Money(50),
      ]);
    });

    test('negative total', () {
      expect(splitByWeights(m('-1000'), [3, 1]), [m('-750'), m('-250')]);
    });

    test('large total and weights do not overflow', () {
      const total = Money(999999999999999);
      final split = splitByWeights(total, [1000000007, 999999937, 3]);
      expect(split.fold(Money.zero, (a, b) => a + b), total);
    });

    test('parts always add back to the total', () {
      final weightSets = [
        [1],
        [1, 2, 3],
        [5, 0, 5],
        [7, 11, 13, 17],
        [100, 1],
      ];
      for (final weights in weightSets) {
        for (final minor in [0, 1, 3, 997, 100000, -4321]) {
          final split = splitByWeights(Money(minor), weights);
          expect(split, hasLength(weights.length));
          expect(split.fold(Money.zero, (a, b) => a + b), Money(minor));
        }
      }
    });

    test('rejects empty, negative or all-zero weights', () {
      expect(() => splitByWeights(m('10'), []), throwsArgumentError);
      expect(() => splitByWeights(m('10'), [1, -1]), throwsArgumentError);
      expect(() => splitByWeights(m('10'), [0, 0]), throwsArgumentError);
    });
  });

  group('CategoryBudget', () {
    test('rejects a negative limit', () {
      expect(
        () => CategoryBudget(category: 'Food', limit: m('-1')),
        throwsArgumentError,
      );
    });

    test('rejects a blank category', () {
      expect(
        () => CategoryBudget(category: '  ', limit: m('100')),
        throwsArgumentError,
      );
    });
  });

  group('monthlyReport', () {
    final budgets = [
      CategoryBudget(category: 'Food', limit: m('8000')),
      CategoryBudget(category: 'Transport', limit: m('2000')),
      CategoryBudget(category: 'Fun', limit: m('1000')),
    ];

    test('sums spend per category and sets a level for each line', () {
      final report = monthlyReport(
        budgets: budgets,
        entries: [
          spend('Food', '2500', 2026, 3),
          spend('Food', '1200.50', 2026, 3),
          spend('Transport', '1700', 2026, 3),
          spend('Fun', '1000.01', 2026, 3),
        ],
        year: 2026,
        month: 3,
      );
      final byCategory = {for (final l in report.lines) l.category: l};

      expect(byCategory['Food']!.spent, m('3700.50'));
      expect(byCategory['Food']!.remaining, m('4299.50'));
      expect(byCategory['Food']!.level, BudgetLevel.onTrack);
      expect(byCategory['Food']!.usedBasisPoints, 4625);

      expect(byCategory['Transport']!.level, BudgetLevel.nearLimit);
      expect(byCategory['Transport']!.usedBasisPoints, 8500);

      expect(byCategory['Fun']!.level, BudgetLevel.over);
      expect(byCategory['Fun']!.remaining, m('-0.01'));
    });

    test('keeps the order of the budgets', () {
      final report = monthlyReport(
        budgets: budgets,
        entries: [],
        year: 2026,
        month: 3,
      );
      expect(report.lines.map((l) => l.category), ['Food', 'Transport', 'Fun']);
      expect(report.lines.every((l) => l.spent == Money.zero), isTrue);
      expect(report.lines.every((l) => l.level == BudgetLevel.onTrack), isTrue);
    });

    test('exactly at the limit is near the limit, not over', () {
      final report = monthlyReport(
        budgets: budgets,
        entries: [spend('Fun', '1000', 2026, 3)],
        year: 2026,
        month: 3,
      );
      expect(report.lines.last.level, BudgetLevel.nearLimit);
      expect(report.lines.last.remaining, Money.zero);
      expect(report.lines.last.usedBasisPoints, 10000);
    });

    test('threshold is inclusive, one paisa below is on track', () {
      BudgetLevel levelFor(String amount) => monthlyReport(
        budgets: budgets,
        entries: [spend('Transport', amount, 2026, 3)],
        year: 2026,
        month: 3,
      ).lines[1].level;
      expect(levelFor('1600'), BudgetLevel.nearLimit);
      expect(levelFor('1599.99'), BudgetLevel.onTrack);
    });

    test('custom threshold', () {
      final report = monthlyReport(
        budgets: budgets,
        entries: [spend('Transport', '1000', 2026, 3)],
        year: 2026,
        month: 3,
        nearLimitBasisPoints: 5000,
      );
      expect(report.lines[1].level, BudgetLevel.nearLimit);
    });

    test('ignores other months, including the same month in another year', () {
      final report = monthlyReport(
        budgets: budgets,
        entries: [
          spend('Food', '100', 2026, 3, 1),
          spend('Food', '100', 2026, 3, 31),
          spend('Food', '999', 2026, 2, 28),
          spend('Food', '999', 2026, 4, 1),
          spend('Food', '999', 2025, 3, 15),
        ],
        year: 2026,
        month: 3,
      );
      expect(report.lines.first.spent, m('200'));
    });

    test('refunds lower the spend and can make it negative', () {
      final report = monthlyReport(
        budgets: budgets,
        entries: [
          spend('Fun', '1200', 2026, 3),
          spend('Fun', '-300', 2026, 3),
          spend('Transport', '-50', 2026, 3),
        ],
        year: 2026,
        month: 3,
      );
      expect(report.lines[2].spent, m('900'));
      expect(report.lines[2].level, BudgetLevel.nearLimit);
      expect(report.lines[1].spent, m('-50'));
      expect(report.lines[1].level, BudgetLevel.onTrack);
      expect(report.lines[1].usedBasisPoints, -250);
    });

    test('spend in categories without a budget is reported as unbudgeted', () {
      final report = monthlyReport(
        budgets: budgets,
        entries: [
          spend('Gifts', '750', 2026, 3),
          spend('Health', '250.25', 2026, 3),
          spend('Gifts', '5000', 2026, 4),
        ],
        year: 2026,
        month: 3,
      );
      expect(report.unbudgeted, m('1000.25'));
      expect(report.totalSpent, Money.zero);
    });

    test('totals', () {
      final report = monthlyReport(
        budgets: budgets,
        entries: [spend('Food', '100', 2026, 3), spend('Fun', '50', 2026, 3)],
        year: 2026,
        month: 3,
      );
      expect(report.totalLimit, m('11000'));
      expect(report.totalSpent, m('150'));
    });

    test('a zero limit: nothing spent is on track, any spend is over', () {
      final zero = [CategoryBudget(category: 'Eating out', limit: Money.zero)];
      final none = monthlyReport(
        budgets: zero,
        entries: [],
        year: 2026,
        month: 3,
      );
      expect(none.lines.single.level, BudgetLevel.onTrack);
      expect(none.lines.single.usedBasisPoints, isNull);

      final some = monthlyReport(
        budgets: zero,
        entries: [spend('Eating out', '0.01', 2026, 3)],
        year: 2026,
        month: 3,
      );
      expect(some.lines.single.level, BudgetLevel.over);
      expect(some.lines.single.usedBasisPoints, isNull);
    });

    test('rejects a bad month, a bad threshold and duplicate budgets', () {
      expect(
        () =>
            monthlyReport(budgets: budgets, entries: [], year: 2026, month: 0),
        throwsArgumentError,
      );
      expect(
        () =>
            monthlyReport(budgets: budgets, entries: [], year: 2026, month: 13),
        throwsArgumentError,
      );
      expect(
        () => monthlyReport(
          budgets: budgets,
          entries: [],
          year: 2026,
          month: 3,
          nearLimitBasisPoints: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => monthlyReport(
          budgets: budgets,
          entries: [],
          year: 2026,
          month: 3,
          nearLimitBasisPoints: 10001,
        ),
        throwsArgumentError,
      );
      expect(
        () => monthlyReport(
          budgets: [
            CategoryBudget(category: 'Food', limit: m('1')),
            CategoryBudget(category: 'Food', limit: m('2')),
          ],
          entries: [],
          year: 2026,
          month: 3,
        ),
        throwsArgumentError,
      );
    });

    test('splitting a shared bill then budgeting my share', () {
      // A 2,450.00 dinner split 3 ways; my share is the first part.
      final shares = splitEvenly(m('2450'), 3);
      expect(shares, [m('816.67'), m('816.67'), m('816.66')]);
      final report = monthlyReport(
        budgets: [CategoryBudget(category: 'Eating out', limit: m('1000'))],
        entries: [
          Entry(
            category: 'Eating out',
            amount: shares.first,
            date: DateTime(2026, 3, 14),
          ),
        ],
        year: 2026,
        month: 3,
      );
      expect(report.lines.single.level, BudgetLevel.nearLimit);
      expect(report.lines.single.remaining, m('183.33'));
    });
  });
}
