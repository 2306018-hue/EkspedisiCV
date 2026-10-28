import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app_tokens.dart';

final NumberFormat _idrFormat = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

/// Formats integer Rupiah cleanly (e.g. Rp125.000).
String formatRupiah(int amount) => _idrFormat.format(amount);

/// Monetary text enforcing tabular figures for vertical column alignment.
class MoneyText extends StatelessWidget {
  const MoneyText({
    super.key,
    required this.amount,
    this.style,
    this.color,
  });

  final int amount;
  final TextStyle? style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final base = style ?? AppTypography.numberMedium(context, color: color);
    return Text(
      formatRupiah(amount),
      style: base.copyWith(
        color: color ?? base.color,
        fontFeatures: AppTypography.tabular,
      ),
    );
  }
}
