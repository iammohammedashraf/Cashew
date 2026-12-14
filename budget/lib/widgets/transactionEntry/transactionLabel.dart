import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';

class TransactionLabel extends StatelessWidget {
  const TransactionLabel({
    required this.transaction,
    this.category,
    required this.fontSize,
    super.key,
  });
  final Transaction transaction;
  final TransactionCategory? category;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return transaction.name != ""
        ? TransactionTitleNameLabel(
            transaction: transaction, fontSize: fontSize)
        : TransactionCategoryNameLabel(
            transaction: transaction, fontSize: fontSize);
  }
}

class TransactionTitleNameLabel extends StatelessWidget {
  const TransactionTitleNameLabel(
      {required this.transaction, required this.fontSize, super.key});
  final Transaction transaction;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return TextFont(
      text: transaction.name,
      fontSize: fontSize,
      maxLines:
          appStateSettings["fadeTransactionNameOverflows"] == false ? null : 1,
      overflow: appStateSettings["fadeTransactionNameOverflows"] == false
          ? null
          : TextOverflow.fade,
      softWrap: appStateSettings["fadeTransactionNameOverflows"] == false
          ? null
          : false,
    );
  }
}

class TransactionCategoryNameLabel extends StatelessWidget {
  const TransactionCategoryNameLabel({
    required this.transaction,
    this.category,
    required this.fontSize,
    super.key,
  });
  final Transaction transaction;
  final TransactionCategory? category;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return category == null
        ? StreamBuilder<TransactionCategory>(
            stream: database.getCategory(transaction.categoryFk).$1,
            builder: (context, snapshot) {
              if (snapshot.hasData) {
                return TextFont(
                  text: snapshot.data!.name,
                  fontSize: fontSize,
                  maxLines:
                      appStateSettings["fadeTransactionNameOverflows"] == false
                          ? null
                          : 1,
                  overflow:
                      appStateSettings["fadeTransactionNameOverflows"] == false
                          ? null
                          : TextOverflow.fade,
                  softWrap:
                      appStateSettings["fadeTransactionNameOverflows"] == false
                          ? null
                          : false,
                );
              }
              return SizedBox.shrink();
            },
          )
        : TextFont(
            text: category!.name,
            fontSize: fontSize,
            maxLines: appStateSettings["fadeTransactionNameOverflows"] == false
                ? null
                : 1,
            overflow: appStateSettings["fadeTransactionNameOverflows"] == false
                ? null
                : TextOverflow.fade,
            softWrap: appStateSettings["fadeTransactionNameOverflows"] == false
                ? null
                : false,
          );
  }
}

// Puts the time of the transaction after a label, when the setting is on.
// The entry itself only shows the day, in a date divider, so this is the only
// place the time of a transaction is visible in a list.
class TransactionTimeLabel extends StatelessWidget {
  const TransactionTimeLabel({
    required this.transaction,
    required this.fontSize,
    super.key,
  });
  final Transaction transaction;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6),
      child: TextFont(
        text: getWordedTime(
          Localizations.localeOf(context).toString(),
          transaction.dateCreated,
        ),
        fontSize: fontSize - 2,
        textColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
        maxLines: 1,
        overflow: TextOverflow.fade,
        softWrap: false,
      ),
    );
  }
}

class TransactionLabelWithTime extends StatelessWidget {
  const TransactionLabelWithTime({
    required this.label,
    required this.transaction,
    required this.fontSize,
    super.key,
  });
  final Widget label;
  final Transaction transaction;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    if (appStateSettings["showTransactionTime"] != true) return label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: label),
        TransactionTimeLabel(transaction: transaction, fontSize: fontSize),
      ],
    );
  }
}

Future<String> getTransactionLabel(Transaction transaction,
    {TransactionCategory? category}) async {
  if (transaction.name.trim() == "") {
    if (category == null) {
      TransactionCategory categorySearch =
          await database.getCategory(transaction.categoryFk).$2;
      return categorySearch.name.capitalizeFirst;
    } else {
      return category.name.capitalizeFirst;
    }
  } else {
    return transaction.name.capitalizeFirst;
  }
}

String getTransactionLabelSync(
    Transaction transaction, TransactionCategory? category) {
  if (transaction.name.trim() == "") {
    return category?.name.capitalizeFirst ?? transaction.name.capitalizeFirst;
  } else {
    return transaction.name.capitalizeFirst;
  }
}
