import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../features/finance/domain/finance_entities.dart';
import '../../features/pos/domain/pos_entities.dart';
import '../../features/pos/presentation/thermal_receipt_widget.dart';
import '../../features/stock/domain/stock_entities.dart';
import '../../features/warehouse_purchase/domain/purchase_entities.dart';
import '../design_system/design_system.dart';

/// Professional PDF document generator for CV Madi Jaya (Leles, Garut).
/// Supports Chrome web print/download dialog and native Android PDF print/share.
abstract final class PdfExportService {
  static final _navy = PdfColor.fromInt(0xFF0F4C81);
  static final _amber = PdfColor.fromInt(0xFFD97706);
  static final _ink = PdfColor.fromInt(0xFF0F172A);
  static final _muted = PdfColor.fromInt(0xFF475569);
  static final _border = PdfColor.fromInt(0xFFCBD5E1);
  static final _surfaceAlt = PdfColor.fromInt(0xFFF8FAFC);
  static final _danger = PdfColor.fromInt(0xFFDC2626);
  static final _success = PdfColor.fromInt(0xFF15803D);

  static String _fmtDate(String iso) {
    if (iso.length >= 16) {
      return iso.substring(0, 16).replaceAll('T', ' ');
    }
    return iso;
  }

  static Future<void> _presentPdf(
    String filename,
    Future<Uint8List> Function(PdfPageFormat format) builder, {
    PdfPageFormat format = PdfPageFormat.a4,
  }) async {
    await Printing.layoutPdf(
      name: filename,
      format: format,
      onLayout: builder,
    );
  }

  static Future<pw.MemoryImage?> _loadLogoImage() async {
    try {
      final data = await rootBundle.load('assets/images/splash_logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static Future<pw.MemoryImage?> _loadThermalLogoImage() async {
    try {
      final data = await rootBundle.load('assets/images/thermal_logo_mono.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static pw.Widget _buildLetterhead({
    required String docTitle,
    required String docSubtitle,
    pw.ImageProvider? logoImage,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _navy, width: 1.5),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            children: [
              if (logoImage != null)
                pw.Container(
                  width: 44,
                  height: 44,
                  padding: const pw.EdgeInsets.all(2),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: _border, width: 0.8),
                  ),
                  child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                )
              else
                pw.Container(
                  width: 40,
                  height: 40,
                  decoration: pw.BoxDecoration(
                    color: _navy,
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: _amber, width: 1.5),
                  ),
                  alignment: pw.Alignment.center,
                  child: pw.Text(
                    'MJ',
                    style: pw.TextStyle(
                      font: pw.Font.helveticaBold(),
                      color: PdfColors.white,
                      fontSize: 16,
                    ),
                  ),
                ),
              pw.SizedBox(width: 10),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'CV MADI JAYA',
                    style: pw.TextStyle(
                      font: pw.Font.helveticaBold(),
                      fontSize: 15,
                      color: _navy,
                    ),
                  ),
                  pw.Text(
                    'Distribusi Makanan Ringan - Leles, Kabupaten Garut',
                    style: pw.TextStyle(
                      font: pw.Font.helvetica(),
                      fontSize: 9.5,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                docTitle,
                style: pw.TextStyle(
                  font: pw.Font.helveticaBold(),
                  fontSize: 13,
                  color: _ink,
                ),
              ),
              pw.Text(
                docSubtitle,
                style: pw.TextStyle(
                  font: pw.Font.helvetica(),
                  fontSize: 9,
                  color: _muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _cell(
    String text, {
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          font: bold ? pw.Font.helveticaBold() : pw.Font.helvetica(),
          fontSize: 9.5,
          color: color ?? _ink,
        ),
      ),
    );
  }

  static pw.Widget _summaryRow(
    String label,
    String value, {
    bool bold = false,
    PdfColor? valueColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: bold ? pw.Font.helveticaBold() : pw.Font.helvetica(),
              fontSize: bold ? 10.5 : 9.5,
              color: _ink,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: bold ? pw.Font.helveticaBold() : pw.Font.helvetica(),
              fontSize: bold ? 10.5 : 9.5,
              color: valueColor ?? _ink,
            ),
          ),
        ],
      ),
    );
  }

  static List<pw.Widget> _buildInvoiceWidgets(InvoiceReceiptData r) {
    final statusLabel = switch (r.paymentStatus) {
      'paid' => 'LUNAS',
      'partial' => 'BAYAR SEBAGIAN',
      _ => 'PIUTANG / TEMPO',
    };

    return [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Toko: ${r.storeName} (${r.storeCode})',
                style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 10.5),
              ),
              if (r.storeAddress != null && r.storeAddress!.isNotEmpty)
                pw.Text(
                  r.storeAddress!,
                  style: pw.TextStyle(fontSize: 9, color: _muted),
                ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'No. Nota: ${r.invoiceNo}',
                style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 10),
              ),
              pw.Text(
                'Tanggal: ${_fmtDate(r.createdAt)}',
                style: pw.TextStyle(fontSize: 9, color: _muted),
              ),
              pw.Text(
                'Status: $statusLabel${r.isRevised ? " (Direvisi)" : ""}',
                style: pw.TextStyle(
                  font: pw.Font.helveticaBold(),
                  fontSize: 9,
                  color: r.paymentStatus == 'paid' ? _success : _danger,
                ),
              ),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Table(
        border: pw.TableBorder.all(color: _border, width: 0.7),
        columnWidths: const {
          0: pw.FlexColumnWidth(3.4),
          1: pw.FlexColumnWidth(1.8),
          2: pw.FlexColumnWidth(1.5),
          3: pw.FlexColumnWidth(1.8),
        },
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: _surfaceAlt),
            children: [
              _cell('Nama Produk', bold: true),
              _cell('Qty', bold: true, align: pw.TextAlign.right),
              _cell('Harga/Pak', bold: true, align: pw.TextAlign.right),
              _cell('Subtotal', bold: true, align: pw.TextAlign.right),
            ],
          ),
          for (final item in r.items)
            pw.TableRow(
              children: [
                _cell('${item.productCode} - ${item.productName}'),
                _cell(
                  formatPakWithBal(item.qtyPakTotal, item.pakPerBal),
                  align: pw.TextAlign.right,
                ),
                _cell(
                  formatRupiah(item.sellPricePak),
                  align: pw.TextAlign.right,
                ),
                _cell(
                  formatRupiah(item.subtotal),
                  bold: true,
                  align: pw.TextAlign.right,
                ),
              ],
            ),
        ],
      ),
      if (r.bsItems.isNotEmpty) ...[
        pw.SizedBox(height: 10),
        pw.Text(
          'Rincian Retur BS (Pemotong Tagihan)',
          style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 10),
        ),
        pw.SizedBox(height: 4),
        pw.Table(
          border: pw.TableBorder.all(color: _border, width: 0.7),
          columnWidths: const {
            0: pw.FlexColumnWidth(3.4),
            1: pw.FlexColumnWidth(1.2),
            2: pw.FlexColumnWidth(1.6),
            3: pw.FlexColumnWidth(1.8),
          },
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: _surfaceAlt),
              children: [
                _cell('Kategori BS / Produk', bold: true),
                _cell('Pak', bold: true, align: pw.TextAlign.right),
                _cell('Potongan/Pak', bold: true, align: pw.TextAlign.right),
                _cell('Subtotal', bold: true, align: pw.TextAlign.right),
              ],
            ),
            for (final bs in r.bsItems)
              pw.TableRow(
                children: [
                  _cell(
                    bs.productName != null
                        ? '${bs.categoryName} (${bs.productName})'
                        : bs.categoryName,
                  ),
                  _cell('${bs.qtyPak}', align: pw.TextAlign.right),
                  _cell(formatRupiah(bs.unitValue), align: pw.TextAlign.right),
                  _cell(
                    '-${formatRupiah(bs.subtotalValue)}',
                    align: pw.TextAlign.right,
                    color: _danger,
                  ),
                ],
              ),
          ],
        ),
      ],
      pw.SizedBox(height: 10),
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: _surfaceAlt,
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: _border, width: 0.7),
        ),
        child: pw.Column(
          children: [
            _summaryRow('Total Belanja Kotor', formatRupiah(r.grossTotal)),
            if (r.bsDeductionTotal > 0)
              _summaryRow(
                'Potongan Retur BS',
                '-${formatRupiah(r.bsDeductionTotal)}',
                valueColor: _danger,
              ),
            if (r.depositUsed > 0)
              _summaryRow(
                'Pemakaian Saldo Deposit',
                '-${formatRupiah(r.depositUsed)}',
                valueColor: _danger,
              ),
            pw.Divider(color: _border),
            _summaryRow(
              'Total Tagihan Bersih',
              formatRupiah(r.netPayable),
              bold: true,
              valueColor: _navy,
            ),
            _summaryRow(
              'Sudah Dibayar (${r.paymentMethod == "cash" ? "Tunai" : r.paymentMethod == "bank_transfer" ? "Transfer Bank" : "Piutang"})',
              formatRupiah(r.paidAmount),
            ),
            if (r.changeAmount > 0)
              _summaryRow('Kembalian Tunai', formatRupiah(r.changeAmount)),
            if (r.revisionCashRefund > 0)
              _summaryRow(
                'Pengembalian Kas Revisi',
                formatRupiah(r.revisionCashRefund),
                valueColor: _danger,
              ),
            if (r.remainingDebt > 0)
              _summaryRow(
                'Sisa Piutang${r.dueDate != null ? " (Tempo ${r.dueDate})" : ""}',
                formatRupiah(r.remainingDebt),
                bold: true,
                valueColor: _danger,
              ),
          ],
        ),
      ),
    ];
  }

  static pw.Widget _thermalRow(
    String left,
    String right, {
    bool bold = false,
    double fontSize = 7.5,
  }) {
    final style = pw.TextStyle(
      font: bold ? pw.Font.courierBold() : pw.Font.courier(),
      fontSize: fontSize,
      color: PdfColors.black,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: pw.Text(left, style: style)),
          pw.SizedBox(width: 4),
          pw.Text(right, style: style),
        ],
      ),
    );
  }

  static pw.Widget _thermalDashed({bool doubleLine = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Text(
        doubleLine
            ? '================================'
            : '--------------------------------',
        style: pw.TextStyle(
          font: doubleLine ? pw.Font.courierBold() : pw.Font.courier(),
          fontSize: 7.0,
          color: PdfColors.black,
        ),
      ),
    );
  }

  static Future<void> exportStoreInvoicePdf(InvoiceReceiptData receipt) async {
    final monoLogo = await _loadThermalLogoImage();
    final kasirLabel = receipt.vehicleCode.isNotEmpty
        ? '${receipt.cashierName} (${receipt.vehicleCode})'
        : receipt.cashierName;
    final isPaid =
        receipt.paymentStatus == 'paid' && receipt.remainingDebt == 0;
    final payLabel = switch (receipt.paymentMethod) {
      'cash' => 'Tunai',
      'bank_transfer' => 'Transfer Bank',
      _ => 'Piutang',
    };

    var heightMm = 114.0 + (receipt.items.length * 10.5);
    if (receipt.bsItems.isNotEmpty) {
      heightMm += 8.0 + (receipt.bsItems.length * 6.5);
    }
    if (receipt.bsDeductionTotal > 0) heightMm += 4.5;
    if (receipt.depositUsed > 0) heightMm += 4.5;
    if (receipt.changeAmount > 0) heightMm += 4.5;
    if (receipt.revisionCashRefund > 0) heightMm += 4.5;
    if (receipt.remainingDebt > 0) heightMm += 9.0;
    if (receipt.excessToDeposit > 0) heightMm += 4.5;
    heightMm += 14.0;

    final thermalFormat = PdfPageFormat(
      58 * PdfPageFormat.mm,
      heightMm * PdfPageFormat.mm,
      marginAll: 3 * PdfPageFormat.mm,
    );

    final monoRegular = pw.Font.courier();
    final monoBold = pw.Font.courierBold();
    final baseStyle = pw.TextStyle(
      font: monoRegular,
      fontSize: 7.5,
      color: PdfColors.black,
    );
    final boldStyle = pw.TextStyle(
      font: monoBold,
      fontSize: 7.5,
      color: PdfColors.black,
    );

    await _presentPdf(
      'Nota_${receipt.invoiceNo}.pdf',
      format: thermalFormat,
      (format) async {
        final doc = pw.Document();
        doc.addPage(
          pw.Page(
            pageFormat: thermalFormat,
            build: (_) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                if (monoLogo != null)
                  pw.Center(
                    child: pw.Container(
                      height: 36,
                      margin: const pw.EdgeInsets.only(bottom: 4),
                      child: pw.Image(monoLogo, fit: pw.BoxFit.contain),
                    ),
                  ),
                pw.Text(
                  'CV MADI JAYA',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    font: monoBold,
                    fontSize: 10.5,
                    color: PdfColors.black,
                  ),
                ),
                pw.Text(
                  'Distribusi Snack - Leles, Garut',
                  textAlign: pw.TextAlign.center,
                  style: baseStyle,
                ),
                _thermalDashed(),
                pw.Text('No   : ${receipt.invoiceNo}', style: baseStyle),
                pw.Text(
                  'Tgl  : ${formatThermalDateTime(receipt.createdAt)}',
                  style: baseStyle,
                ),
                pw.Text('Kasir: $kasirLabel', style: baseStyle),
                pw.Text(
                  'Toko : ${receipt.storeName} (${receipt.storeCode})',
                  style: baseStyle,
                ),
                _thermalDashed(),
                for (var i = 0; i < receipt.items.length; i++) ...[
                  if (i > 0) pw.SizedBox(height: 3),
                  pw.Text(receipt.items[i].productName, style: boldStyle),
                  _thermalRow(
                    '${formatThermalItemQty(receipt.items[i])} x ${formatNumberId(receipt.items[i].sellPricePak)}',
                    formatNumberId(receipt.items[i].subtotal),
                    bold: true,
                  ),
                ],
                if (receipt.bsItems.isNotEmpty) ...[
                  _thermalDashed(),
                  pw.Text('Retur BS:', style: boldStyle),
                  for (final bs in receipt.bsItems)
                    _thermalRow(
                      '${bs.categoryName} (${bs.qtyPak} Pak)',
                      '-${formatNumberId(bs.subtotalValue)}',
                    ),
                ],
                _thermalDashed(),
                _thermalRow('Subtotal', formatNumberId(receipt.grossTotal)),
                if (receipt.bsDeductionTotal > 0)
                  _thermalRow(
                    'Potongan BS',
                    '-${formatNumberId(receipt.bsDeductionTotal)}',
                  ),
                if (receipt.depositUsed > 0)
                  _thermalRow(
                    'Pakai Deposit',
                    '-${formatNumberId(receipt.depositUsed)}',
                  ),
                _thermalDashed(doubleLine: true),
                _thermalRow(
                  'TOTAL TAGIHAN',
                  formatNumberId(receipt.netPayable),
                  bold: true,
                  fontSize: 8.5,
                ),
                _thermalRow(
                  payLabel,
                  receipt.paymentMethod == 'cash' && receipt.cashReceived > 0
                      ? formatNumberId(receipt.cashReceived)
                      : formatNumberId(receipt.paidAmount),
                ),
                if (receipt.changeAmount > 0)
                  _thermalRow(
                    'Kembalian',
                    formatNumberId(receipt.changeAmount),
                  ),
                if (receipt.revisionCashRefund > 0)
                  _thermalRow(
                    'Kembali Revisi',
                    formatNumberId(receipt.revisionCashRefund),
                  ),
                if (receipt.remainingDebt > 0) ...[
                  _thermalRow(
                    'Sisa Piutang',
                    formatNumberId(receipt.remainingDebt),
                    bold: true,
                  ),
                  if (receipt.dueDate != null)
                    _thermalRow(
                      'Jatuh Tempo',
                      formatThermalDateOnly(receipt.dueDate),
                    ),
                ],
                if (receipt.excessToDeposit > 0)
                  _thermalRow(
                    'Masuk Deposit',
                    formatNumberId(receipt.excessToDeposit),
                  ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Status: ${isPaid ? "LUNAS" : "BELUM LUNAS"}',
                  style: boldStyle,
                ),
                _thermalDashed(),
                pw.Text(
                  'Terima kasih atas pesanan Anda',
                  textAlign: pw.TextAlign.center,
                  style: boldStyle,
                ),
                pw.Text(
                  'Simpan nota ini sebagai bukti transaksi yang sah.',
                  textAlign: pw.TextAlign.center,
                  style: baseStyle,
                ),
              ],
            ),
          ),
        );
        return doc.save();
      },
    );
  }

  static List<pw.Widget> _buildWarehousePurchaseWidgets(
    WarehousePurchaseDetail detail,
  ) {
    final s = detail.summary;
    return [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Gudang: ${s.warehouseName}',
                style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 10.5),
              ),
              pw.Text(
                'Sumber Input: ${s.sourceType == "ocr" ? "Scan Nota OCR" : "Input Manual"}',
                style: pw.TextStyle(fontSize: 9, color: _muted),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'No. Nota: ${s.invoiceNo ?? "Tanpa No."}',
                style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 10),
              ),
              pw.Text(
                'Tanggal: ${_fmtDate(s.purchasedAt)}',
                style: pw.TextStyle(fontSize: 9, color: _muted),
              ),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Table(
        border: pw.TableBorder.all(color: _border, width: 0.7),
        columnWidths: const {
          0: pw.FlexColumnWidth(2.8),
          1: pw.FlexColumnWidth(1.8),
          2: pw.FlexColumnWidth(1.6),
          3: pw.FlexColumnWidth(1.4),
          4: pw.FlexColumnWidth(1.7),
        },
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: _surfaceAlt),
            children: [
              _cell('Produk', bold: true),
              _cell('Mobil Tujuan', bold: true),
              _cell('Qty', bold: true, align: pw.TextAlign.right),
              _cell('Modal/Pak', bold: true, align: pw.TextAlign.right),
              _cell('Subtotal', bold: true, align: pw.TextAlign.right),
            ],
          ),
          for (final item in detail.items)
            pw.TableRow(
              children: [
                _cell('${item.productCode} - ${item.productName}'),
                _cell(item.vehicleName),
                _cell(
                  formatPakWithBal(item.qtyPakTotal, item.pakPerBal),
                  align: pw.TextAlign.right,
                ),
                _cell(
                  formatRupiah(item.unitCostPak),
                  align: pw.TextAlign.right,
                ),
                _cell(
                  formatRupiah(item.subtotalCost),
                  bold: true,
                  align: pw.TextAlign.right,
                ),
              ],
            ),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: _surfaceAlt,
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: _border, width: 0.7),
        ),
        child: pw.Column(
          children: [
            _summaryRow(
              'Total Muat (${s.totalPak} Pak)',
              formatRupiah(s.totalCost),
              bold: true,
              valueColor: _navy,
            ),
            _summaryRow('Sudah Dibayar', formatRupiah(s.paidAmount)),
            if (s.remainingPayable > 0)
              _summaryRow(
                'Sisa Kewajiban Gudang',
                formatRupiah(s.remainingPayable),
                bold: true,
                valueColor: _danger,
              ),
            if (s.bsOriginTotal > 0 || s.bsCreditActual > 0) ...[
              pw.Divider(color: _border),
              _summaryRow('Potongan BS Asal', formatRupiah(s.bsOriginTotal)),
              _summaryRow(
                'Kredit Aktual Gudang',
                formatRupiah(s.bsCreditActual),
              ),
              _summaryRow(
                'Selisih Penebusan BS',
                formatRupiah(s.bsVariance),
                bold: true,
                valueColor: s.bsVariance >= 0 ? _success : _danger,
              ),
            ],
          ],
        ),
      ),
    ];
  }

  static Future<void> exportWarehousePurchasePdf(
    WarehousePurchaseDetail detail,
  ) async {
    final invoiceLabel = detail.summary.invoiceNo ?? 'GDG-${detail.summary.id}';
    final logoImage = await _loadLogoImage();
    await _presentPdf('MuatGudang_$invoiceLabel.pdf', (format) async {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(24),
          header: (_) => _buildLetterhead(
            docTitle: 'NOTA MUAT BARANG GUDANG',
            docSubtitle: detail.summary.warehouseName,
            logoImage: logoImage,
          ),
          build: (_) => [
            pw.SizedBox(height: 12),
            ..._buildWarehousePurchaseWidgets(detail),
          ],
        ),
      );
      return doc.save();
    });
  }

  static Future<void> exportMultiStoreInvoicesPdf({
    required String tripCode,
    required List<InvoiceReceiptData> invoices,
  }) async {
    final totalGross = invoices.fold(0, (s, i) => s + i.grossTotal);
    final totalNet = invoices.fold(0, (s, i) => s + i.netPayable);
    final totalPaid = invoices.fold(0, (s, i) => s + i.paidAmount);
    final totalDebt = invoices.fold(0, (s, i) => s + i.remainingDebt);

    final logoImage = await _loadLogoImage();
    await _presentPdf('Transaksi_Toko_$tripCode.pdf', (format) async {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(24),
          header: (_) => _buildLetterhead(
            docTitle: 'LAPORAN TRANSAKSI TOKO',
            docSubtitle: 'Trip: $tripCode (${invoices.length} nota)',
            logoImage: logoImage,
          ),
          build: (_) => [
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _surfaceAlt,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _border, width: 0.7),
              ),
              child: pw.Column(
                children: [
                  _summaryRow('Jumlah Nota Terpilih', '${invoices.length} nota'),
                  _summaryRow('Total Penjualan Kotor', formatRupiah(totalGross)),
                  _summaryRow(
                    'Total Tagihan Bersih',
                    formatRupiah(totalNet),
                    bold: true,
                    valueColor: _navy,
                  ),
                  _summaryRow('Total Terbayar', formatRupiah(totalPaid)),
                  _summaryRow(
                    'Total Sisa Piutang',
                    formatRupiah(totalDebt),
                    bold: true,
                    valueColor: totalDebt > 0 ? _danger : _success,
                  ),
                ],
              ),
            ),
            for (var i = 0; i < invoices.length; i++) ...[
              pw.SizedBox(height: 16),
              pw.Divider(color: _navy, thickness: 1),
              pw.SizedBox(height: 8),
              ..._buildInvoiceWidgets(invoices[i]),
            ],
          ],
        ),
      );
      return doc.save();
    });
  }

  static Future<void> exportWarehouseRecapPdf({
    required String tripCode,
    required List<WarehousePurchaseDetail> purchases,
  }) async {
    final totalCost = purchases.fold(0, (s, p) => s + p.summary.totalCost);
    final totalPak = purchases.fold(0, (s, p) => s + p.summary.totalPak);

    final logoImage = await _loadLogoImage();
    await _presentPdf('Rekap_Muat_Gudang_$tripCode.pdf', (format) async {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(24),
          header: (_) => _buildLetterhead(
            docTitle: 'REKAP MUAT BARANG GUDANG',
            docSubtitle: 'Trip: $tripCode (${purchases.length} nota)',
            logoImage: logoImage,
          ),
          build: (_) => [
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _surfaceAlt,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _border, width: 0.7),
              ),
              child: pw.Column(
                children: [
                  _summaryRow('Jumlah Nota Gudang', '${purchases.length} nota'),
                  _summaryRow('Total Muatan', '$totalPak Pak'),
                  _summaryRow(
                    'Total Nilai Pembelian',
                    formatRupiah(totalCost),
                    bold: true,
                    valueColor: _navy,
                  ),
                ],
              ),
            ),
            for (var i = 0; i < purchases.length; i++) ...[
              pw.SizedBox(height: 16),
              pw.Divider(color: _navy, thickness: 1),
              pw.SizedBox(height: 8),
              ..._buildWarehousePurchaseWidgets(purchases[i]),
            ],
          ],
        ),
      );
      return doc.save();
    });
  }

  static Future<void> exportTripClosingReportPdf({
    required TripReconciliationReport report,
    required int effectiveCommission,
    required int effectiveNetProfit,
    String? noteOverride,
  }) async {
    final logoImage = await _loadLogoImage();
    final effectiveNote = (noteOverride != null && noteOverride.trim().isNotEmpty)
        ? noteOverride.trim()
        : report.reconciliationNote;

    await _presentPdf('Laporan_Selesai_${report.tripCode}.pdf', (format) async {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(24),
          header: (_) => _buildLetterhead(
            docTitle: 'LAPORAN REKONSILIASI & TUTUP TRIP',
            docSubtitle:
                '${report.tripCode} | ${report.isClosed ? "TERKUNCI" : "BERJALAN"}',
            logoImage: logoImage,
          ),
          build: (_) => [
            pw.SizedBox(height: 10),
            pw.Text(
              '1. PERHITUNGAN KEUANGAN, KAS WAJIB SETOR & LABA',
              style: pw.TextStyle(
                font: pw.Font.helveticaBold(),
                fontSize: 10.5,
                color: _navy,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _surfaceAlt,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _border, width: 0.7),
              ),
              child: pw.Column(
                children: [
                  _summaryRow('Uang Jalan / Kas Awal', formatRupiah(report.openingCash)),
                  _summaryRow('(+) Tunai Nota Baru', formatRupiah(report.cashNewInvoices)),
                  _summaryRow('(+) Pelunasan Piutang Lama', formatRupiah(report.cashOldReceivables)),
                  _summaryRow('(-) Biaya Operasional Jalan', formatRupiah(-report.totalExpenses)),
                  pw.Divider(color: _border),
                  _summaryRow(
                    'KAS WAJIB SETOR',
                    formatRupiah(report.kasWajibSetor),
                    bold: true,
                    valueColor: _navy,
                  ),
                  pw.SizedBox(height: 4),
                  _summaryRow('Transfer Bank (Disetujui / Menunggu)', '${formatRupiah(report.confirmedTransferTotal)} / ${formatRupiah(report.pendingTransferTotal)}'),
                  pw.Divider(color: _border),
                  _summaryRow('Omzet Penjualan Kotor', formatRupiah(report.grossRevenue)),
                  _summaryRow('(-) Total HPP Terjual', formatRupiah(-report.totalHpp)),
                  _summaryRow('Laba Kotor Barang', formatRupiah(report.grossProfit), bold: true),
                  _summaryRow('(+/-) Selisih Penebusan BS Gudang', formatRupiah(report.bsVarianceTotal)),
                  _summaryRow('(-) Biaya Operasional Jalan', formatRupiah(-report.totalExpenses)),
                  _summaryRow('(-) Komisi Kru (di luar kas mobil)', formatRupiah(-effectiveCommission)),
                  _summaryRow(
                    'LABA BERSIH PERJALANAN',
                    formatRupiah(effectiveNetProfit),
                    bold: true,
                    valueColor: effectiveNetProfit >= 0 ? _success : _danger,
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              '2. CATATAN TOTAL BARANG BS (${report.totalBsQtyPak} Pak | ${formatRupiah(report.totalBsReturnValue)})',
              style: pw.TextStyle(
                font: pw.Font.helveticaBold(),
                fontSize: 10.5,
                color: _navy,
              ),
            ),
            pw.SizedBox(height: 4),
            if (report.bsDetailedItems.isEmpty)
              pw.Text('Tidak ada retur BS pada perjalanan ini.', style: pw.TextStyle(fontSize: 9.5, color: _muted))
            else
              pw.Table(
                border: pw.TableBorder.all(color: _border, width: 0.6),
                columnWidths: {
                  0: const pw.FlexColumnWidth(1.4),
                  1: const pw.FlexColumnWidth(2.6),
                  2: const pw.FlexColumnWidth(2.0),
                  3: const pw.FlexColumnWidth(1.0),
                  4: const pw.FlexColumnWidth(1.5),
                },
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: _surfaceAlt),
                    children: [
                      _cell('Kemasan/Isi', bold: true),
                      _cell('Produk & Toko', bold: true),
                      _cell('Kategori / Gudang', bold: true),
                      _cell('Qty', bold: true, align: pw.TextAlign.right),
                      _cell('Potongan', bold: true, align: pw.TextAlign.right),
                    ],
                  ),
                  for (final b in report.bsDetailedItems)
                    pw.TableRow(
                      children: [
                        _cell(b.packSizeLabel),
                        _cell('${b.productName}\n(${b.storeName})'),
                        _cell('${b.categoryName}\n${b.warehouseName}'),
                        _cell('${b.qtyPak} Pak', align: pw.TextAlign.right),
                        _cell(formatRupiah(b.totalValue), align: pw.TextAlign.right),
                      ],
                    ),
                ],
              ),
            pw.SizedBox(height: 12),
            pw.Text(
              '3. CATATAN HUTANG TIAP TOKO (${report.storeDebts.length} toko | Total ${formatRupiah(report.totalStoreDebtOutstanding)})',
              style: pw.TextStyle(
                font: pw.Font.helveticaBold(),
                fontSize: 10.5,
                color: _navy,
              ),
            ),
            pw.SizedBox(height: 4),
            if (report.storeDebts.isEmpty)
              pw.Text('Semua tagihan toko berstatus lunas.', style: pw.TextStyle(fontSize: 9.5, color: _muted))
            else
              pw.Table(
                border: pw.TableBorder.all(color: _border, width: 0.6),
                columnWidths: {
                  0: const pw.FlexColumnWidth(2.8),
                  1: const pw.FlexColumnWidth(1.2),
                  2: const pw.FlexColumnWidth(1.6),
                  3: const pw.FlexColumnWidth(1.7),
                  4: const pw.FlexColumnWidth(1.7),
                },
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: _surfaceAlt),
                    children: [
                      _cell('Toko', bold: true),
                      _cell('Nota', bold: true, align: pw.TextAlign.right),
                      _cell('Tempo Terdekat', bold: true),
                      _cell('Baru Trip Ini', bold: true, align: pw.TextAlign.right),
                      _cell('Total Hutang', bold: true, align: pw.TextAlign.right),
                    ],
                  ),
                  for (final d in report.storeDebts)
                    pw.TableRow(
                      children: [
                        _cell('${d.storeName} (${d.storeCode})'),
                        _cell('${d.unpaidInvoiceCount} nota', align: pw.TextAlign.right),
                        _cell(d.nearestDueDate ?? (d.hasOverdue ? 'Lewat Tempo' : '-')),
                        _cell(formatRupiah(d.tripNewDebt), align: pw.TextAlign.right),
                        _cell(formatRupiah(d.totalOutstandingDebt), bold: true, align: pw.TextAlign.right, color: d.hasOverdue ? _danger : _ink),
                      ],
                    ),
                ],
              ),
            pw.SizedBox(height: 12),
            pw.Text(
              '4. SISA BARANG TIDAK KELUAR DI MOBIL (${report.totalRemainingPak} Pak | Nilai HPP ${formatRupiah(report.totalRemainingHppValue)})',
              style: pw.TextStyle(
                font: pw.Font.helveticaBold(),
                fontSize: 10.5,
                color: _navy,
              ),
            ),
            pw.SizedBox(height: 4),
            if (report.remainingStocks.isEmpty)
              pw.Text('Seluruh muatan armada terjual habis.', style: pw.TextStyle(fontSize: 9.5, color: _muted))
            else
              pw.Table(
                border: pw.TableBorder.all(color: _border, width: 0.6),
                columnWidths: {
                  0: const pw.FlexColumnWidth(2.5),
                  1: const pw.FlexColumnWidth(2.5),
                  2: const pw.FlexColumnWidth(1.8),
                  3: const pw.FlexColumnWidth(1.7),
                },
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: _surfaceAlt),
                    children: [
                      _cell('Produk & Kemasan', bold: true),
                      _cell('Sisa Per Mobil', bold: true),
                      _cell('Total Sisa', bold: true, align: pw.TextAlign.right),
                      _cell('Nilai HPP', bold: true, align: pw.TextAlign.right),
                    ],
                  ),
                  for (final r in report.remainingStocks)
                    pw.TableRow(
                      children: [
                        _cell('${r.productName}\n(Isi ${r.pakPerBal}/Bal)'),
                        _cell(r.vehicleBreakdown.map((v) => '${v.vehicleCode}: ${v.qtyPak} Pak').join(', ')),
                        _cell(formatPakWithBal(r.totalQtyPak, r.pakPerBal), bold: true, align: pw.TextAlign.right),
                        _cell(formatRupiah(r.hppValueTotal), align: pw.TextAlign.right),
                      ],
                    ),
                ],
              ),
            if (effectiveNote != null && effectiveNote.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text(
                'Catatan Rekonsiliasi: $effectiveNote',
                style: pw.TextStyle(fontSize: 9.5, color: _ink),
              ),
            ],
            pw.SizedBox(height: 8),
            pw.Text(
              'Dicetak oleh sistem CV Madi Jaya - ${_fmtDate(DateTime.now().toIso8601String())}',
              style: pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
          ],
        ),
      );
      return doc.save();
    });
  }
}
