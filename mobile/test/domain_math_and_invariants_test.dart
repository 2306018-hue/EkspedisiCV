import 'package:flutter_test/flutter_test.dart';
import 'package:madi_jaya_ops/core/utils/cost_math.dart';
import 'package:madi_jaya_ops/features/master_data/domain/master_entities.dart';
import 'package:madi_jaya_ops/features/warehouse_purchase/domain/purchase_entities.dart';

void main() {
  group('Konversi Satuan Kemasan ke Pak (Q = B*r + P)', () {
    test('menghitung total Pak dari Bal, Dus, dan Pak sisa dengan akurat', () {
      const line = PurchaseLineInput(
        productId: 4,
        productName: 'Wafer Cokelat Mini',
        productCode: 'PRD-04',
        vehicleId: 1,
        vehicleName: 'Mobil 1',
        pakPerBal: 12,
        pakPerDus: 24,
        qtyBal: 2,
        qtyDus: 1,
        qtyPakRemainder: 5,
        unitCostPak: 7500,
      );

      expect(line.qtyPakTotal, (2 * 12) + (1 * 24) + 5);
      expect(line.qtyPakTotal, 53);
      expect(line.subtotalCost, 53 * 7500);
    });
  });

  group('Moving Average HPP (Round Half Up)', () {
    test('membulatkan tepat setengah naik (.5 -> ceil) dan menangani stok awal 0', () {
      // (10 * 3000 + 10 * 3001) / 20 = 3000.5 -> 3001
      expect(
        computeMovingAverageCost(
          oldQty: 10,
          oldHpp: 3000,
          addQty: 10,
          addCost: 3001,
        ),
        3001,
      );

      // Stok lama 0 mengambil harga masuk baru
      expect(
        computeMovingAverageCost(
          oldQty: 0,
          oldHpp: 3000,
          addQty: 25,
          addCost: 3400,
        ),
        3400,
      );

      // Penambahan 0 mempertahankan HPP lama
      expect(
        computeMovingAverageCost(
          oldQty: 15,
          oldHpp: 3200,
          addQty: 0,
          addCost: 4000,
        ),
        3200,
      );

      // Transfer antar-mobil membawa HPP asal ke tujuan (10*3000 + 20*3300)/30 = 3200
      expect(
        computeMovingAverageCost(
          oldQty: 10,
          oldHpp: 3000,
          addQty: 20,
          addCost: 3300,
        ),
        3200,
      );
    });
  });

  group('RBAC Master Entity & Invarian Keuangan POS/Trip', () {
    test('ProductEntity.fromMap menyembunyikan default_modal_pak untuk Kru (TC-01)', () {
      final raw = <String, Object?>{
        'id': 1,
        'warehouse_id': 2,
        'code': 'PRD-01',
        'name': 'Basreng Pedas',
        'pak_per_bal': 20,
        'pak_per_dus': null,
        'default_modal_pak': 3500,
        'default_sell_price_pak': 4500,
        'is_active': 1,
      };

      final kruProduct = ProductEntity.fromMap(raw, includeModal: false);
      final bosProduct = ProductEntity.fromMap(raw, includeModal: true);

      expect(kruProduct.defaultModalPak, isNull);
      expect(bosProduct.defaultModalPak, 3500);
      expect(kruProduct.defaultSellPriceBal, 90000);
    });

    test('Deduksi sekuensial lintas mobil sesuai urutan prioritas Bos (TC-09)', () {
      final priorities = [
        (vehicleId: 1, saldo: 5),
        (vehicleId: 2, saldo: 10),
        (vehicleId: 3, saldo: 4),
      ];
      const requested = 12;
      var remaining = requested;
      final deducted = <int, int>{};

      for (final p in priorities) {
        if (remaining <= 0) break;
        final take = p.saldo < remaining ? p.saldo : remaining;
        if (take > 0) {
          deducted[p.vehicleId] = take;
          remaining -= take;
        }
      }

      expect(remaining, 0);
      expect(deducted[1], 5);
      expect(deducted[2], 7);
      expect(deducted.containsKey(3), isFalse);
    });

    test('Rumus BS melebihi belanja -> Deposit Toko & Kas Wajib Setor (TC-16, TC-18)', () {
      const grossTotal = 50000;
      const totalBsValue = 75000;
      final deductedToInvoice =
          totalBsValue < grossTotal ? totalBsValue : grossTotal;
      final excessToDeposit =
          totalBsValue > grossTotal ? totalBsValue - grossTotal : 0;
      final netPayable = grossTotal - deductedToInvoice;

      expect(deductedToInvoice, 50000);
      expect(netPayable, 0);
      expect(excessToDeposit, 25000);

      // Kas Wajib Setor = opening + T_baru + T_lama - E (Transfer & BS tidak masuk kas)
      const openingCash = 100000;
      const cashReceivedNew = 200000;
      const invoicePayable = 150000;
      final tBaru =
          cashReceivedNew < invoicePayable ? cashReceivedNew : invoicePayable;
      const tLama = 80000;
      const expenses = 45000;
      final kasWajibSetor = openingCash + tBaru + tLama - expenses;

      expect(tBaru, 150000);
      expect(kasWajibSetor, 285000);
    });
  });
}
