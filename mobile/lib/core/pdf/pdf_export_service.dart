import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../features/pos/domain/pos_entities.dart';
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
    Future<Uint8List> Function(PdfPageFormat format) builder,
  ) async {
    await Printing.layoutPdf(
      name: filename,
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
                    'Distribusi Makanan Ringan • Leles, Kabupaten Garut',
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
              font: bold ? pw.Font.helveticaBold() : pw.Font.courierBold(),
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
                _cell('${item.productCode} — ${item.productName}'),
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

  static Future<void> exportStoreInvoicePdf(InvoiceReceiptData receipt) async {
    final logoImage = await _loadLogoImage();
    await _presentPdf('Nota_${receipt.invoiceNo}.pdf', (format) async {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(24),
          header: (_) => _buildLetterhead(
            docTitle: 'NOTA PENJUALAN TOKO',
            docSubtitle: receipt.invoiceNo,
            logoImage: logoImage,
          ),
          build: (_) => [
            pw.SizedBox(height: 12),
            ..._buildInvoiceWidgets(receipt),
          ],
        ),
      );
      return doc.save();
    });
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
                _cell('${item.productCode} — ${item.productName}'),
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
}
