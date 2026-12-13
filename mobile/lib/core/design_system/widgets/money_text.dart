import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../app_tokens.dart';

final NumberFormat _idrFormat = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

final NumberFormat _plainIdFormat = NumberFormat.decimalPattern('id_ID');

/// Formats integer Rupiah cleanly (e.g. Rp125.000).
String formatRupiah(int amount) => _idrFormat.format(amount);

/// Formats integer with Indonesian thousands dots without prefix (e.g. 174.500).
String formatNumberId(int amount) => _plainIdFormat.format(amount);

/// Extracts integer value from formatted string (e.g. "174.500" -> 174500).
int parseFormattedDigits(String raw) {
  final digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digitsOnly.isEmpty) return 0;
  return int.tryParse(digitsOnly) ?? 0;
}

/// Formats cart quantity summary cleanly without redundant zeros:
/// - `1 Bal (20 Pak)` when pak remainder == 0
/// - `5 Pak` when bal == 0
/// - `1 Bal 5 Pak (25 Pak)` when both > 0
String formatOrderQtyLabel(int qtyBal, int qtyPakRemainder, int totalPak) {
  if (qtyBal > 0 && qtyPakRemainder == 0) {
    return '$qtyBal Bal ($totalPak Pak)';
  }
  if (qtyBal == 0) {
    return '$totalPak Pak';
  }
  return '$qtyBal Bal $qtyPakRemainder Pak ($totalPak Pak)';
}

/// Input formatter adding Indonesian thousands dot separators dynamically.
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    final parsed = int.tryParse(digits) ?? 0;
    final formatted = formatNumberId(parsed);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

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
