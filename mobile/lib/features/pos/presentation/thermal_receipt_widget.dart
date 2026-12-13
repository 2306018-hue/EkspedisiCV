import 'package:flutter/material.dart';

import '../../../core/design_system/design_system.dart';
import '../domain/pos_entities.dart';

/// Formats ISO timestamp to DD/MM/YYYY HH:mm for 58mm thermal receipts.
String formatThermalDateTime(String iso) {
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso.length >= 16 ? iso.substring(0, 16) : iso;
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final y = dt.year.toString();
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$d/$m/$y $hh:$mm';
}

/// Formats DD/MM/YYYY from ISO date string.
String formatThermalDateOnly(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '-';
  final dt = DateTime.tryParse(iso.trim());
  if (dt == null) return iso;
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final y = dt.year.toString();
  return '$d/$m/$y';
}

/// Formats quantity compactly for 58mm receipt lines (e.g. `1 Bal/20 Pak` or `5 Pak`).
String formatThermalItemQty(ReceiptItemLine item) {
  if (item.qtyBal > 0 && item.qtyPakRemainder == 0) {
    return '${item.qtyBal} Bal/${item.qtyPakTotal} Pak';
  }
  if (item.qtyBal == 0) {
    return '${item.qtyPakTotal} Pak';
  }
  return '${item.qtyBal} Bal ${item.qtyPakRemainder} Pak';
}

/// Pads left + right text to fit cleanly inside a 32-column thermal line.
String padThermalPair(String left, String right, {int width = 32}) {
  final cleanLeft = left.trim();
  final cleanRight = right.trim();
  final spaces = width - cleanLeft.length - cleanRight.length;
  if (spaces >= 1) {
    return '$cleanLeft${' ' * spaces}$cleanRight';
  }
  final maxLeft = (width - cleanRight.length - 1).clamp(4, width);
  final clippedLeft = cleanLeft.length > maxLeft
      ? cleanLeft.substring(0, maxLeft)
      : cleanLeft;
  final remaining = (width - clippedLeft.length - cleanRight.length).clamp(1, width);
  return '$clippedLeft${' ' * remaining}$cleanRight';
}

/// Generates uniform 32-column monospace receipt text for WhatsApp sharing
/// and 58mm fallback thermal printing.
String buildThermalReceiptText32(InvoiceReceiptData r) {
  const dash = '--------------------------------';
  const eq = '================================';
  final buf = StringBuffer();
  buf.writeln('CV MADI JAYA');
  buf.writeln('Distribusi Snack - Leles, Garut');
  buf.writeln(dash);
  buf.writeln('No   : ${r.invoiceNo}');
  buf.writeln('Tgl  : ${formatThermalDateTime(r.createdAt)}');
  final kasir = r.vehicleCode.isNotEmpty
      ? '${r.cashierName} (${r.vehicleCode})'
      : r.cashierName;
  buf.writeln('Kasir: $kasir');
  buf.writeln('Toko : ${r.storeName} (${r.storeCode})');
  buf.writeln(dash);

  for (final item in r.items) {
    buf.writeln(item.productName);
    final qtyUnit =
        '${formatThermalItemQty(item)} x ${formatNumberId(item.sellPricePak)}';
    buf.writeln(padThermalPair(qtyUnit, formatNumberId(item.subtotal)));
  }

  if (r.bsItems.isNotEmpty) {
    buf.writeln(dash);
    buf.writeln('Retur BS:');
    for (final bs in r.bsItems) {
      buf.writeln(
        padThermalPair(
          '${bs.categoryName} (${bs.qtyPak} Pak)',
          '-${formatNumberId(bs.subtotalValue)}',
        ),
      );
    }
  }

  buf.writeln(dash);
  buf.writeln(padThermalPair('Subtotal', formatNumberId(r.grossTotal)));
  if (r.bsDeductionTotal > 0) {
    buf.writeln(
      padThermalPair('Potongan BS', '-${formatNumberId(r.bsDeductionTotal)}'),
    );
  }
  if (r.depositUsed > 0) {
    buf.writeln(
      padThermalPair('Pakai Deposit', '-${formatNumberId(r.depositUsed)}'),
    );
  }
  buf.writeln(eq);
  buf.writeln(padThermalPair('TOTAL TAGIHAN', formatNumberId(r.netPayable)));

  final payLabel = switch (r.paymentMethod) {
    'cash' => 'Tunai',
    'bank_transfer' => 'Transfer',
    _ => 'Piutang',
  };
  final payVal = r.paymentMethod == 'cash' && r.cashReceived > 0
      ? formatNumberId(r.cashReceived)
      : formatNumberId(r.paidAmount);
  buf.writeln(padThermalPair(payLabel, payVal));

  if (r.changeAmount > 0) {
    buf.writeln(padThermalPair('Kembalian', formatNumberId(r.changeAmount)));
  }
  if (r.revisionCashRefund > 0) {
    buf.writeln(
      padThermalPair('Kembali Revisi', formatNumberId(r.revisionCashRefund)),
    );
  }
  if (r.remainingDebt > 0) {
    buf.writeln(
      padThermalPair('Sisa Piutang', formatNumberId(r.remainingDebt)),
    );
    if (r.dueDate != null) {
      buf.writeln('Jatuh Tempo: ${formatThermalDateOnly(r.dueDate)}');
    }
  }
  if (r.excessToDeposit > 0) {
    buf.writeln(
      padThermalPair('Masuk Deposit', formatNumberId(r.excessToDeposit)),
    );
  }
  final isPaid = r.paymentStatus == 'paid' && r.remainingDebt == 0;
  buf.writeln('Status: ${isPaid ? "LUNAS" : "BELUM LUNAS"}');
  buf.writeln(dash);
  buf.writeln('Terima kasih atas pesanan Anda');
  buf.writeln('Simpan nota ini sebagai bukti');
  buf.writeln('transaksi yang sah.');
  return buf.toString();
}

/// Realistic 58mm thermal paper receipt preview matching printed ESC/POS output 1:1.
class ThermalReceiptPreview extends StatelessWidget {
  const ThermalReceiptPreview({super.key, required this.receipt});

  final InvoiceReceiptData receipt;

  static const _monoStyle = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    height: 1.35,
    color: Colors.black,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const _monoBold = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w700,
    color: Colors.black,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final kasirLabel = receipt.vehicleCode.isNotEmpty
        ? '${receipt.cashierName} (${receipt.vehicleCode})'
        : receipt.cashierName;
    final isPaid =
        receipt.paymentStatus == 'paid' && receipt.remainingDebt == 0;
    final payMethodLabel = switch (receipt.paymentMethod) {
      'cash' => 'Tunai',
      'bank_transfer' => 'Transfer Bank',
      _ => 'Piutang',
    };

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 316),
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipPath(
            clipper: _SerratedReceiptClipper(),
            child: Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Image.asset(
                      'assets/images/thermal_logo_mono.png',
                      height: 54,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'CV MADI JAYA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.black,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Text(
                    'Distribusi Snack - Leles, Garut',
                    textAlign: TextAlign.center,
                    style: _monoStyle,
                  ),
                  const _DashedLine(),
                  _MetaRow(label: 'No   :', value: receipt.invoiceNo),
                  _MetaRow(
                    label: 'Tgl  :',
                    value: formatThermalDateTime(receipt.createdAt),
                  ),
                  _MetaRow(label: 'Kasir:', value: kasirLabel),
                  _MetaRow(
                    label: 'Toko :',
                    value: '${receipt.storeName} (${receipt.storeCode})',
                  ),
                  if (receipt.printedAt != null || receipt.isRevised) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (receipt.printedAt != null)
                          _TagStamp(label: 'SUDAH DICETAK'),
                        if (receipt.isRevised) _TagStamp(label: 'DIREVISI'),
                      ],
                    ),
                  ],
                  const _DashedLine(),
                  for (var i = 0; i < receipt.items.length; i++) ...[
                    if (i > 0) const SizedBox(height: 6),
                    Text(
                      receipt.items[i].productName,
                      style: _monoBold,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${formatThermalItemQty(receipt.items[i])} x ${formatNumberId(receipt.items[i].sellPricePak)}',
                            style: _monoStyle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatNumberId(receipt.items[i].subtotal),
                          style: _monoBold,
                        ),
                      ],
                    ),
                  ],
                  if (receipt.bsItems.isNotEmpty) ...[
                    const _DashedLine(),
                    const Text('Retur BS:', style: _monoBold),
                    const SizedBox(height: 2),
                    for (final bs in receipt.bsItems)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${bs.categoryName} (${bs.qtyPak} Pak)',
                              overflow: TextOverflow.ellipsis,
                              style: _monoStyle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '-${formatNumberId(bs.subtotalValue)}',
                            style: _monoStyle,
                          ),
                        ],
                      ),
                  ],
                  const _DashedLine(),
                  _TotalRow(
                    label: 'Subtotal',
                    value: formatNumberId(receipt.grossTotal),
                  ),
                  if (receipt.bsDeductionTotal > 0)
                    _TotalRow(
                      label: 'Potongan BS',
                      value: '-${formatNumberId(receipt.bsDeductionTotal)}',
                    ),
                  if (receipt.depositUsed > 0)
                    _TotalRow(
                      label: 'Pakai Deposit',
                      value: '-${formatNumberId(receipt.depositUsed)}',
                    ),
                  const _DoubleDashedLine(),
                  _TotalRow(
                    label: 'TOTAL TAGIHAN',
                    value: formatNumberId(receipt.netPayable),
                    bold: true,
                    fontSize: 13.5,
                  ),
                  const SizedBox(height: 2),
                  _TotalRow(
                    label: payMethodLabel,
                    value: receipt.paymentMethod == 'cash' &&
                            receipt.cashReceived > 0
                        ? formatNumberId(receipt.cashReceived)
                        : formatNumberId(receipt.paidAmount),
                  ),
                  if (receipt.changeAmount > 0)
                    _TotalRow(
                      label: 'Kembalian',
                      value: formatNumberId(receipt.changeAmount),
                    ),
                  if (receipt.revisionCashRefund > 0)
                    _TotalRow(
                      label: 'Kembali Revisi',
                      value: formatNumberId(receipt.revisionCashRefund),
                    ),
                  if (receipt.remainingDebt > 0) ...[
                    _TotalRow(
                      label: 'Sisa Piutang',
                      value: formatNumberId(receipt.remainingDebt),
                      bold: true,
                    ),
                    if (receipt.dueDate != null)
                      _TotalRow(
                        label: 'Jatuh Tempo',
                        value: formatThermalDateOnly(receipt.dueDate),
                      ),
                  ],
                  if (receipt.excessToDeposit > 0)
                    _TotalRow(
                      label: 'Masuk Deposit',
                      value: formatNumberId(receipt.excessToDeposit),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Status: ${isPaid ? "LUNAS" : "BELUM LUNAS"}',
                    style: _monoBold,
                  ),
                  const _DashedLine(),
                  const Text(
                    'Terima kasih atas pesanan Anda',
                    textAlign: TextAlign.center,
                    style: _monoBold,
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Simpan nota ini sebagai bukti\ntransaksi yang sah.',
                    textAlign: TextAlign.center,
                    style: _monoStyle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: ThermalReceiptPreview._monoStyle),
        const SizedBox(width: 4),
        Expanded(
          child: Text(value, style: ThermalReceiptPreview._monoStyle),
        ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.fontSize = 12,
  });

  final String label;
  final String value;
  final bool bold;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = (bold
            ? ThermalReceiptPreview._monoBold
            : ThermalReceiptPreview._monoStyle)
        .copyWith(fontSize: fontSize);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 8),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _TagStamp extends StatelessWidget {
  const _TagStamp({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black87, width: 1),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.black,
        ),
      ),
    );
  }
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Text(
        '--------------------------------',
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: ThermalReceiptPreview._monoStyle,
      ),
    );
  }
}

class _DoubleDashedLine extends StatelessWidget {
  const _DoubleDashedLine();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '================================',
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: ThermalReceiptPreview._monoBold,
      ),
    );
  }
}

class _SerratedReceiptClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const toothWidth = 10.0;
    const toothHeight = 6.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - toothHeight);

    var x = size.width;
    while (x > 0) {
      final nextX = (x - toothWidth / 2).clamp(0.0, size.width);
      final endX = (x - toothWidth).clamp(0.0, size.width);
      path.lineTo(nextX, size.height);
      path.lineTo(endX, size.height - toothHeight);
      x -= toothWidth;
    }

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
