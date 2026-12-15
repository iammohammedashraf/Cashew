import 'package:budget/functions/balanceTotals.dart';
import 'package:flutter_test/flutter_test.dart';

WalletBalance wallet(
  String pk,
  double balance, {
  String currency = "EGP",
  int decimals = 2,
}) {
  return WalletBalance(
    walletPk: pk,
    name: pk,
    currency: currency,
    decimals: decimals,
    balance: balance,
  );
}

CurrencyTotal totalFor(List<CurrencyTotal> totals, String currency) {
  return totals.firstWhere((CurrencyTotal total) => total.currency == currency);
}

void main() {
  group("a wallet's balance", () {
    test("is the sum of its paid transactions, income positive and expense negative", () {
      // +500 salary, -120 groceries, -30.25 fuel
      expect(walletBalance([500, -120, -30.25]), 349.75);
    });

    test("is exactly zero for a wallet with no transactions", () {
      // The database returns no balance at all for a wallet that has never been used.
      expect(balanceOrZero(null), 0.0);
      final List<CurrencyTotal> totals =
          totalsByCurrency([wallet("empty", balanceOrZero(null))]);
      expect(totals.length, 1);
      expect(totals.single.total, 0.0);
      expect(totals.single.walletCount, 1);
    });

    test("can be negative, and keeps its sign", () {
      expect(walletBalance([-250]), -250);
      final List<CurrencyTotal> totals = totalsByCurrency([
        wallet("cash", 100),
        wallet("card", -250),
      ]);
      expect(totals.single.total, -150);
    });
  });

  group("totals per currency", () {
    test("two wallets in the same currency are added together", () {
      final List<CurrencyTotal> totals = totalsByCurrency([
        wallet("cash", 120.50),
        wallet("bank", 30.25),
      ]);
      expect(totals.length, 1);
      expect(totals.single.currency, "EGP");
      expect(totals.single.total, 150.75);
      expect(totals.single.walletCount, 2);
    });

    test("wallets in different currencies are totalled separately, never added together", () {
      final List<CurrencyTotal> totals = totalsByCurrency([
        wallet("cash", 1000, currency: "EGP"),
        wallet("usd", 20, currency: "USD"),
        wallet("bank", 250, currency: "EGP"),
      ]);
      expect(totals.length, 2);
      expect(totalFor(totals, "EGP").total, 1250);
      expect(totalFor(totals, "EGP").walletCount, 2);
      expect(totalFor(totals, "USD").total, 20);
      expect(totalFor(totals, "USD").walletCount, 1);
      // Nothing anywhere in the result is the two currencies summed as if they were one.
      for (final CurrencyTotal total in totals) {
        expect(total.total == 1270, isFalse);
      }
    });

    test("a negative balance in a second currency stays in that currency", () {
      final List<CurrencyTotal> totals = totalsByCurrency([
        wallet("cash", 500, currency: "EGP"),
        wallet("loan", -300, currency: "USD"),
      ]);
      expect(totalFor(totals, "EGP").total, 500);
      expect(totalFor(totals, "USD").total, -300);
    });

    test("the primary currency is listed first and the rest keep their order", () {
      final List<CurrencyTotal> totals = totalsByCurrency(
        [
          wallet("a", 1, currency: "USD"),
          wallet("b", 2, currency: "EGP"),
          wallet("c", 3, currency: "SAR"),
        ],
        primaryCurrency: "EGP",
      );
      expect(totals.map((CurrencyTotal total) => total.currency).toList(),
          ["EGP", "USD", "SAR"]);
    });

    test("a currency that is not the primary keeps the order it appeared in", () {
      final List<CurrencyTotal> totals = totalsByCurrency(
        [
          wallet("a", 1, currency: "USD"),
          wallet("b", 2, currency: "EGP"),
        ],
        primaryCurrency: "SAR",
      );
      expect(totals.map((CurrencyTotal total) => total.currency).toList(),
          ["USD", "EGP"]);
    });

    test("cents do not drift: 0.10 + 0.20 is exactly 0.30", () {
      // In plain doubles 0.10 + 0.20 is 0.30000000000000004, which would show as a wrong cent.
      expect(walletBalance([0.1, 0.2]), 0.30);
      final List<CurrencyTotal> totals =
          totalsByCurrency([wallet("a", 0.1), wallet("b", 0.2)]);
      expect(totals.single.total, 0.30);
    });

    test("a wallet with fewer decimals does not lose its neighbour's cents", () {
      final List<CurrencyTotal> totals = totalsByCurrency([
        wallet("whole", 1000, decimals: 0),
        wallet("cents", 0.55, decimals: 2),
      ]);
      expect(totals.single.decimals, 2);
      expect(totals.single.total, 1000.55);
    });

    test("the wallets behind a total are the wallets that were given", () {
      final List<WalletBalance> wallets = [
        wallet("cash", 1000, currency: "EGP"),
        wallet("usd", 20, currency: "USD"),
        wallet("bank", 250, currency: "EGP"),
      ];
      final List<WalletBalance> inEgp = walletsInCurrency(wallets, "EGP");
      expect(inEgp.map((WalletBalance w) => w.walletPk).toList(), ["cash", "bank"]);
      double sum = 0;
      for (final WalletBalance w in inEgp) {
        sum += w.balance;
      }
      expect(sum, totalsByCurrency(wallets).first.total);
    });
  });

  group("a transfer between two of his own wallets", () {
    // A transfer writes one transaction in each wallet, with the same note and the same
    // amount moved: out of the source, into the destination.
    const double transfer = 100;

    test("is counted once: it moves money between wallets and leaves the total alone", () {
      final double cashBefore = walletBalance([500]);
      final double bankBefore = walletBalance([-200]);
      final double totalBefore = totalsByCurrency([
        wallet("cash", cashBefore),
        wallet("bank", bankBefore),
      ]).single.total;

      // The transfer itself: out of cash, into bank.
      final double cashAfter = walletBalance([500, -transfer]);
      final double bankAfter = walletBalance([-200, transfer]);
      final List<CurrencyTotal> totalsAfter = totalsByCurrency([
        wallet("cash", cashAfter),
        wallet("bank", bankAfter),
      ]);

      expect(cashAfter, 400);
      expect(bankAfter, -100);
      expect(totalsAfter.single.total, totalBefore);
      expect(totalsAfter.single.total, 300);
    });

    test("is not double counted when the same ledger is summed twice by mistake", () {
      // Every amount in both wallets, summed as one list, equals the sum of the two balances.
      // If a leg were counted in both wallets, these two numbers would differ by the transfer.
      final List<double> everyAmount = [500, -transfer, -200, transfer];
      final double fromEveryAmount = walletBalance(everyAmount);
      final double fromWalletBalances = walletBalance([500, -transfer]) +
          walletBalance([-200, transfer]);
      expect(fromEveryAmount, fromWalletBalances);
      expect(fromEveryAmount, 300);
    });

    test("across two currencies each leg lands in its own currency and neither is added", () {
      // 100 USD sent from an EGP wallet at 92 EGP per USD.
      final List<CurrencyTotal> totals = totalsByCurrency([
        wallet("egp", walletBalance([1000, -9200]), currency: "EGP"),
        wallet("usd", walletBalance([0, 100]), currency: "USD"),
      ]);
      expect(totalFor(totals, "EGP").total, -8200);
      expect(totalFor(totals, "USD").total, 100);
      // The EGP side is not also counted as USD, and the two are not added to each other.
      expect(totals.length, 2);
    });
  });

  group("the correction written for a wallet", () {
    test("is the new amount minus the current balance", () {
      expect(correctionDifference(newAmount: 250, currentBalance: 100), 150);
      expect(correctionDifference(newAmount: 50, currentBalance: 100), -50);
    });

    test("works from a negative balance in both directions", () {
      // Owing 50 and saying the real balance is owing 80: 30 more spent.
      expect(correctionDifference(newAmount: -80, currentBalance: -50), -30);
      // Owing 50 and saying it is really 0: 50 paid off.
      expect(correctionDifference(newAmount: 0, currentBalance: -50), 50);
    });

    test("is zero for an untouched wallet, so nothing is written", () {
      expect(correctionDifference(newAmount: 1234.56, currentBalance: 1234.56), 0);
    });

    test("rounds a value with more decimals than the wallet shows to the nearest cent", () {
      expect(correctionDifference(newAmount: 10.0056, currentBalance: 0), 10.01);
      expect(correctionDifference(newAmount: 10.0041, currentBalance: 0), 10.0);
    });
  });
}
