<?php

namespace App\Services;

use App\Exceptions\DomainRuleException;
use App\Models\BsCategory;
use App\Models\Invoice;
use App\Models\Payment;
use App\Models\Product;
use App\Models\Store;
use App\Models\StoreVisit;
use App\Models\Trip;
use App\Models\Vehicle;
use App\Models\Warehouse;

class ClientUuidResolverService
{
    public function resolveTrip(?int $id, ?string $clientUuid, bool $lock = false): Trip
    {
        $query = Trip::query();
        if ($lock) {
            $query->lockForUpdate();
        }

        if ($clientUuid !== null && $clientUuid !== '') {
            $found = (clone $query)->where('client_uuid', $clientUuid)->first();
            if ($found) {
                return $found;
            }
        }

        if ($id !== null && $id > 0) {
            $found = (clone $query)->where('id', $id)->first();
            if ($found) {
                return $found;
            }
        }

        throw new DomainRuleException(
            'Data perjalanan (trip) tidak ditemukan di server.',
            404,
            'TRIP_NOT_FOUND',
            ['trip' => ['Perjalanan tidak ditemukan.']]
        );
    }

    public function resolveStore(?int $id, ?string $clientUuid, bool $lock = false): Store
    {
        $query = Store::query();
        if ($lock) {
            $query->lockForUpdate();
        }

        if ($clientUuid !== null && $clientUuid !== '') {
            $found = (clone $query)->where('client_uuid', $clientUuid)->first();
            if ($found) {
                return $found;
            }
        }

        if ($id !== null && $id > 0) {
            $found = (clone $query)->where('id', $id)->first();
            if ($found) {
                return $found;
            }
        }

        throw new DomainRuleException(
            'Data toko tidak ditemukan di server.',
            404,
            'STORE_NOT_FOUND',
            ['store' => ['Toko tidak ditemukan.']]
        );
    }

    public function resolveInvoice(?int $id, ?string $clientUuid, bool $lock = false): Invoice
    {
        $query = Invoice::query();
        if ($lock) {
            $query->lockForUpdate();
        }

        if ($clientUuid !== null && $clientUuid !== '') {
            $found = (clone $query)->where('client_uuid', $clientUuid)->first();
            if ($found) {
                return $found;
            }
        }

        if ($id !== null && $id > 0) {
            $found = (clone $query)->where('id', $id)->first();
            if ($found) {
                return $found;
            }
        }

        throw new DomainRuleException(
            'Data nota transaksi tidak ditemukan di server.',
            404,
            'INVOICE_NOT_FOUND',
            ['invoice' => ['Nota tidak ditemukan.']]
        );
    }

    public function resolvePayment(?int $id, ?string $clientUuid, bool $lock = false): Payment
    {
        $query = Payment::query();
        if ($lock) {
            $query->lockForUpdate();
        }

        if ($clientUuid !== null && $clientUuid !== '') {
            $found = (clone $query)->where('client_uuid', $clientUuid)->first();
            if ($found) {
                return $found;
            }
        }

        if ($id !== null && $id > 0) {
            $found = (clone $query)->where('id', $id)->first();
            if ($found) {
                return $found;
            }
        }

        throw new DomainRuleException(
            'Data pembayaran tidak ditemukan di server.',
            404,
            'PAYMENT_NOT_FOUND',
            ['payment' => ['Pembayaran tidak ditemukan.']]
        );
    }

    public function resolveVisit(?int $id, ?string $clientUuid): ?StoreVisit
    {
        if ($clientUuid !== null && $clientUuid !== '') {
            $found = StoreVisit::where('client_uuid', $clientUuid)->first();
            if ($found) {
                return $found;
            }
        }

        if ($id !== null && $id > 0) {
            return StoreVisit::find($id);
        }

        return null;
    }

    public function resolveWarehouse(?int $id, ?string $code = null): Warehouse
    {
        if ($code !== null && $code !== '') {
            $found = Warehouse::where('code', $code)->first();
            if ($found) {
                return $found;
            }
        }
        if ($id !== null && $id > 0) {
            $found = Warehouse::find($id);
            if ($found) {
                return $found;
            }
        }

        throw new DomainRuleException('Gudang tidak ditemukan.', 404, 'WAREHOUSE_NOT_FOUND');
    }

    public function resolveProduct(?int $id, ?string $code = null): Product
    {
        if ($code !== null && $code !== '') {
            $found = Product::where('code', $code)->first();
            if ($found) {
                return $found;
            }
        }
        if ($id !== null && $id > 0) {
            $found = Product::find($id);
            if ($found) {
                return $found;
            }
        }

        throw new DomainRuleException('Produk tidak ditemukan.', 404, 'PRODUCT_NOT_FOUND');
    }

    public function resolveVehicle(?int $id, ?string $code = null): Vehicle
    {
        if ($code !== null && $code !== '') {
            $found = Vehicle::where('code', $code)->first();
            if ($found) {
                return $found;
            }
        }
        if ($id !== null && $id > 0) {
            $found = Vehicle::find($id);
            if ($found) {
                return $found;
            }
        }

        throw new DomainRuleException('Armada mobil tidak ditemukan.', 404, 'VEHICLE_NOT_FOUND');
    }

    public function resolveBsCategory(?int $id, ?string $code = null): BsCategory
    {
        if ($code !== null && $code !== '') {
            $found = BsCategory::where('code', $code)->first();
            if ($found) {
                return $found;
            }
        }
        if ($id !== null && $id > 0) {
            $found = BsCategory::find($id);
            if ($found) {
                return $found;
            }
        }

        throw new DomainRuleException('Kategori BS tidak ditemukan.', 404, 'BS_CATEGORY_NOT_FOUND');
    }
}
