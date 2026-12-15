// The arithmetic behind the correct total balance page.
//
// Nothing here imports Flutter or the database: the page and the tests call the same
// functions, so the numbers on the page are the numbers the tests prove.
//
// Three rules, in order of importance:
//
// 1. A wallet's balance is the sum of its paid transactions, income positive and expense
//    negative. A transfer between two of the user's own wallets writes one transaction in each
//    wallet, so each leg lands in exactly one balance: the transfer moves money between wallets
//    and leaves the total where it was. It is never counted twice.
// 2. Wallets are totalled per currency. Two currencies are never added together, because the
//    app's exchange rate is a cached approximation of a price, not a price.
// 3. Sums are made in whole minor units (cents), so 0.10 + 0.20 is exactly 0.30 and a long list
//    of balances cannot drift by a fraction of a cent.

/// One wallet's balance, as the page needs it.
class WalletBalance {
  const WalletBalance({
    required this.walletPk,
    required this.name,
    required this.currency,
    required this.decimals,
    required this.balance,
  });

  final String walletPk;
  final String name;

  /// The wallet's own currency. An empty string means the wallet has none set.
  final String currency;

  /// How many decimal places this wallet shows.
  final int decimals;

  /// Income positive, expense negative, in [currency].
  final double balance;
}

/// The total of every wallet that shares one currency.
class CurrencyTotal {
  const CurrencyTotal({
    required this.currency,
    required this.total,
    required this.walletCount,
    required this.decimals,
  });

  final String currency;
  final double total;
  final int walletCount;

  /// The largest number of decimal places among the wallets in this total.
  final int decimals;
}

int _powerOfTen(int exponent) {
  int result = 1;
  for (int i = 0; i < exponent; i++) {
    result *= 10;
  }
  return result;
}

/// [amount] as a whole number of minor units, e.g. 12.34 at 2 decimals is 1234.
int toMinorUnits(double amount, int decimals) =>
    (amount * _powerOfTen(decimals)).round();

/// The inverse of [toMinorUnits].
double fromMinorUnits(int minorUnits, int decimals) =>
    minorUnits / _powerOfTen(decimals);

/// A wallet that has never had a transaction has no balance at all, and counts as zero.
double balanceOrZero(double? balance) => balance ?? 0.0;

/// The balance of one wallet, from the amounts of its paid transactions.
double walletBalance(Iterable<double> amounts, {int decimals = 2}) {
  int minorUnits = 0;
  for (final double amount in amounts) {
    minorUnits += toMinorUnits(amount, decimals);
  }
  return fromMinorUnits(minorUnits, decimals);
}

/// The adjustment to write when the user says a wallet really holds [newAmount].
///
/// Positive adds money (income), negative takes it away (expense). A wallet already at
/// [currentBalance] gives zero, which is why the page does not write anything for an
/// untouched wallet.
double correctionDifference({
  required double newAmount,
  required double currentBalance,
  int decimals = 2,
}) {
  return fromMinorUnits(
    toMinorUnits(newAmount, decimals) - toMinorUnits(currentBalance, decimals),
    decimals,
  );
}

/// One total per currency, the primary currency first and the rest in the order they appear.
///
/// Currencies are never added to each other: a list with wallets in EGP and USD produces two
/// totals, and neither contains the other's money.
List<CurrencyTotal> totalsByCurrency(
  List<WalletBalance> wallets, {
  String? primaryCurrency,
}) {
  final Map<String, List<WalletBalance>> grouped = {};
  final List<String> order = [];
  for (final WalletBalance wallet in wallets) {
    if (grouped.containsKey(wallet.currency) == false) {
      grouped[wallet.currency] = [];
      order.add(wallet.currency);
    }
    grouped[wallet.currency]!.add(wallet);
  }
  if (primaryCurrency != null && grouped.containsKey(primaryCurrency)) {
    order.remove(primaryCurrency);
    order.insert(0, primaryCurrency);
  }

  final List<CurrencyTotal> totals = [];
  for (final String currency in order) {
    final List<WalletBalance> inCurrency = grouped[currency]!;
    int decimals = 0;
    for (final WalletBalance wallet in inCurrency) {
      if (wallet.decimals > decimals) decimals = wallet.decimals;
    }
    int minorUnits = 0;
    for (final WalletBalance wallet in inCurrency) {
      minorUnits += toMinorUnits(wallet.balance, decimals);
    }
    totals.add(CurrencyTotal(
      currency: currency,
      total: fromMinorUnits(minorUnits, decimals),
      walletCount: inCurrency.length,
      decimals: decimals,
    ));
  }
  return totals;
}

/// The wallets behind one currency total, in the order they were given.
List<WalletBalance> walletsInCurrency(
  List<WalletBalance> wallets,
  String currency,
) {
  return [
    for (final WalletBalance wallet in wallets)
      if (wallet.currency == currency) wallet,
  ];
}
