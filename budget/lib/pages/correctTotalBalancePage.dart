import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/functions/balanceTotals.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The total balance page.
///
/// The total is shown once per currency, and under it every wallet that makes up each total,
/// so the number can be traced to the accounts behind it. Tapping a wallet opens the balance
/// correction for that wallet, which writes the same adjusting transaction as before.
///
/// The arithmetic lives in functions/balanceTotals.dart, so the tests prove the numbers this
/// page shows.
class CorrectTotalBalancePage extends StatelessWidget {
  const CorrectTotalBalancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageFramework(
      title: "correct-total-balance".tr(),
      horizontalPaddingConstrained: true,
      scrollToTopButton: true,
      slivers: [
        SliverToBoxAdapter(child: _CorrectTotalBalanceBody()),
      ],
    );
  }
}

class _CorrectTotalBalanceBody extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    AllWallets allWallets = Provider.of<AllWallets>(context);
    return StreamBuilder<List<WalletWithDetails>>(
      stream: database.watchAllWalletsWithDetails(),
      builder: (context, snapshot) {
        if (snapshot.hasData == false) {
          return Container(height: 120);
        }
        List<WalletWithDetails> wallets = snapshot.data!;
        List<WalletBalance> balances = [
          for (WalletWithDetails details in wallets)
            WalletBalance(
              walletPk: details.wallet.walletPk,
              name: details.wallet.name,
              currency: details.wallet.currency ?? "",
              decimals: details.wallet.decimals,
              balance: balanceOrZero(details.totalSpent),
            ),
        ];
        String? primaryCurrency = allWallets
            .indexedByPk[appStateSettings["selectedWalletPk"]]?.currency;
        List<CurrencyTotal> totals = totalsByCurrency(
          balances,
          primaryCurrency: primaryCurrency,
        );
        return Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TotalsCard(totals: totals, walletCount: wallets.length),
              for (CurrencyTotal total in totals) ...[
                _CurrencyHeader(
                  total: total,
                  showHeader: totals.length > 1,
                ),
                for (WalletWithDetails details in wallets)
                  if ((details.wallet.currency ?? "") == total.currency)
                    _WalletBalanceRow(
                      wallet: details.wallet,
                      balance: balanceOrZero(details.totalSpent),
                    ),
              ],
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.totals, required this.walletCount});

  final List<CurrencyTotal> totals;
  final int walletCount;

  @override
  Widget build(BuildContext context) {
    AllWallets allWallets = Provider.of<AllWallets>(context);
    return Container(
      decoration: BoxDecoration(
        color: getColor(context, "lightDarkAccentHeavyLight"),
        borderRadius: BorderRadiusDirectional.circular(15),
        boxShadow: boxShadowCheck(boxShadowGeneral(context)),
      ),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 18,
        vertical: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFont(
            text: "all-accounts".tr(),
            fontSize: 14,
            textColor: getColor(context, "textLight"),
          ),
          const SizedBox(height: 6),
          for (CurrencyTotal total in totals)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 2),
              child: TextFont(
                text: convertToMoney(
                  allWallets,
                  total.total,
                  currencyKey: total.currency,
                  decimals: total.decimals,
                ),
                fontSize: totals.length > 1 ? 28 : 36,
                fontWeight: FontWeight.bold,
                autoSizeText: true,
                maxLines: 1,
                minFontSize: 16,
              ),
            ),
          const SizedBox(height: 4),
          TextFont(
            text: walletCount == 1
                ? "1 " + "account".tr().toLowerCase()
                : walletCount.toString() + " " + "accounts".tr().toLowerCase(),
            fontSize: 13,
            textColor: getColor(context, "textLight"),
          ),
        ],
      ),
    );
  }
}

class _CurrencyHeader extends StatelessWidget {
  const _CurrencyHeader({required this.total, required this.showHeader});

  final CurrencyTotal total;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    if (showHeader == false) return const SizedBox(height: 12);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 20, bottom: 8),
      child: Row(
        children: [
          TextFont(
            text: total.currency.toUpperCase(),
            fontSize: 13,
            fontWeight: FontWeight.bold,
            textColor: getColor(context, "textLight"),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1,
              color: getColor(context, "textLight").withOpacity(0.2),
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletBalanceRow extends StatelessWidget {
  const _WalletBalanceRow({required this.wallet, required this.balance});

  final TransactionWallet wallet;
  final double balance;

  @override
  Widget build(BuildContext context) {
    AllWallets allWallets = Provider.of<AllWallets>(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Tappable(
        borderRadius: 12,
        color: getColor(context, "lightDarkAccentHeavyLight"),
        onTap: () {
          openBottomSheet(
            context,
            fullSnap: true,
            CorrectBalancePopup(wallet: wallet),
          );
        },
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 15,
            vertical: 13,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextFont(
                  text: wallet.name,
                  fontSize: 17,
                  maxLines: 1,
                  autoSizeText: true,
                ),
              ),
              const SizedBox(width: 10),
              TextFont(
                text: convertToMoney(
                  allWallets,
                  balance,
                  currencyKey: wallet.currency,
                  decimals: wallet.decimals,
                ),
                fontSize: 17,
                fontWeight: FontWeight.bold,
                maxLines: 1,
                autoSizeText: true,
              ),
              const SizedBox(width: 4),
              Icon(
                appStateSettings["outlinedIcons"]
                    ? Icons.chevron_right_outlined
                    : Icons.chevron_right_rounded,
                size: 20,
                color: getColor(context, "textLight"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
