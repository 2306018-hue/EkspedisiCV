<?php

namespace Database\Seeders;

use App\Models\BsCategory;
use App\Models\Product;
use App\Models\ProductAlias;
use App\Models\Store;
use App\Models\StoreProductPrice;
use App\Models\User;
use App\Models\Vehicle;
use App\Models\Warehouse;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        User::updateOrCreate(
            ['username' => 'bos'],
            [
                'name' => 'H. Madi (Bos)',
                'email' => 'bos@madijaya.local',
                'password' => Hash::make('bos123'),
                'role' => 'bos',
                'is_active' => true,
            ]
        );

        User::updateOrCreate(
            ['username' => 'kru'],
            [
                'name' => 'Deden Saputra (Kru)',
                'email' => 'kru@madijaya.local',
                'password' => Hash::make('kru123'),
                'role' => 'kru',
                'is_active' => true,
            ]
        );

        $warehouses = [
            ['code' => 'GDG-01', 'name' => 'Gudang Snack Makmur', 'address' => 'Jl. Raya Leles No. 18, Garut', 'phone' => '0812-2100-1101'],
            ['code' => 'GDG-02', 'name' => 'Pabrik Keripik Jaya', 'address' => 'Kp. Cipancar, Leles, Garut', 'phone' => '0812-2100-2202'],
            ['code' => 'GDG-03', 'name' => 'Distributor Biskuit Nusantara', 'address' => 'Jl. Soekarno Hatta No. 412, Bandung', 'phone' => '0813-2200-3303'],
        ];

        $warehouseIds = [];
        foreach ($warehouses as $w) {
            $model = Warehouse::updateOrCreate(
                ['code' => $w['code']],
                [
                    'name' => $w['name'],
                    'address' => $w['address'],
                    'phone' => $w['phone'],
                    'payable_balance' => 0,
                    'is_active' => true,
                ]
            );
            $warehouseIds[$w['code']] = $model->id;
        }

        $products = [
            [
                'code' => 'PRD-01',
                'warehouse_code' => 'GDG-02',
                'name' => 'Basreng Pedas Daun Jeruk 100g',
                'description' => 'Basreng ikan renyah bumbu pedas gurih aroma daun jeruk segar, kemasan 100g, isi 20 pak per bal.',
                'pak_per_bal' => 20,
                'pak_per_dus' => null,
                'default_modal_pak' => 3500,
                'default_sell_price_pak' => 4500,
            ],
            [
                'code' => 'PRD-02',
                'warehouse_code' => 'GDG-02',
                'name' => 'Makaroni Bantet Keju 100g',
                'description' => 'Makaroni bantet tekstur renyah bertabur bumbu keju gurih, kemasan 100g, isi 20 pak per bal.',
                'pak_per_bal' => 20,
                'pak_per_dus' => null,
                'default_modal_pak' => 3200,
                'default_sell_price_pak' => 4000,
            ],
            [
                'code' => 'PRD-03',
                'warehouse_code' => 'GDG-01',
                'name' => 'Keripik Kaca Original 80g',
                'description' => 'Keripik kaca tipis renyah rasa original gurih alami, kemasan 80g, isi 25 pak per bal.',
                'pak_per_bal' => 25,
                'pak_per_dus' => null,
                'default_modal_pak' => 2800,
                'default_sell_price_pak' => 3500,
            ],
            [
                'code' => 'PRD-04',
                'warehouse_code' => 'GDG-03',
                'name' => 'Wafer Cokelat Mini',
                'description' => 'Wafer lapis krim cokelat manis renyah ukuran mini, isi 12 pak per bal (24 pak per dus).',
                'pak_per_bal' => 12,
                'pak_per_dus' => 24,
                'default_modal_pak' => 7500,
                'default_sell_price_pak' => 9000,
            ],
            [
                'code' => 'PRD-05',
                'warehouse_code' => 'GDG-01',
                'name' => 'Kacang Atom Gurih',
                'description' => 'Kacang tanah balut tepung renyah cita rasa bawang gurih, isi 20 pak per bal.',
                'pak_per_bal' => 20,
                'pak_per_dus' => null,
                'default_modal_pak' => 3000,
                'default_sell_price_pak' => 3800,
            ],
            [
                'code' => 'PRD-06',
                'warehouse_code' => 'GDG-03',
                'name' => 'Biskuit Kelapa Renyah',
                'description' => 'Biskuit panggang gurih wangi kelapa alami tekstur renyah, isi 10 pak per bal (20 pak per dus).',
                'pak_per_bal' => 10,
                'pak_per_dus' => 20,
                'default_modal_pak' => 8000,
                'default_sell_price_pak' => 9500,
            ],
        ];

        $productIds = [];
        foreach ($products as $p) {
            $model = Product::updateOrCreate(
                ['code' => $p['code']],
                [
                    'warehouse_id' => $warehouseIds[$p['warehouse_code']],
                    'name' => $p['name'],
                    'description' => $p['description'],
                    'pak_per_bal' => $p['pak_per_bal'],
                    'pak_per_dus' => $p['pak_per_dus'],
                    'default_modal_pak' => $p['default_modal_pak'],
                    'default_sell_price_pak' => $p['default_sell_price_pak'],
                    'is_active' => true,
                ]
            );
            $productIds[$p['code']] = $model->id;
        }

        $bsCategories = [
            ['code' => 'BS-ISI-1', 'name' => 'BS Isi 1', 'warehouse_code' => 'GDG-01', 'deduction_value' => 2000],
            ['code' => 'BS-ISI-6', 'name' => 'BS Isi 6', 'warehouse_code' => 'GDG-02', 'deduction_value' => 2500],
            ['code' => 'BS-ISI-10', 'name' => 'BS Isi 10', 'warehouse_code' => 'GDG-03', 'deduction_value' => 3000],
        ];
        BsCategory::where('code', 'BS-BOCOR')->update(['code' => 'BS-ISI-1', 'name' => 'BS Isi 1', 'deduction_value' => 2000]);
        BsCategory::where('code', 'BS-REMUK')->update(['code' => 'BS-ISI-6', 'name' => 'BS Isi 6', 'deduction_value' => 2500]);
        BsCategory::where('code', 'BS-EXP')->update(['code' => 'BS-ISI-10', 'name' => 'BS Isi 10', 'deduction_value' => 3000]);
        foreach ($bsCategories as $bs) {
            BsCategory::updateOrCreate(
                ['code' => $bs['code']],
                [
                    'name' => $bs['name'],
                    'default_warehouse_id' => $warehouseIds[$bs['warehouse_code']],
                    'deduction_value' => $bs['deduction_value'],
                    'is_active' => true,
                ]
            );
        }

        $vehicles = [
            ['code' => 'MBL-01', 'name' => 'Mobil 1 (Gran Max Box)', 'plate_number' => 'Z 8121 DA', 'vehicle_type' => 'Blind Van / Box'],
            ['code' => 'MBL-02', 'name' => 'Mobil 2 (L300 Bak Tertutup)', 'plate_number' => 'Z 8245 DB', 'vehicle_type' => 'Pick-up L300'],
            ['code' => 'MBL-03', 'name' => 'Mobil 3 (Carry Box)', 'plate_number' => 'Z 8390 DC', 'vehicle_type' => 'Carry Box'],
        ];
        foreach ($vehicles as $v) {
            Vehicle::updateOrCreate(
                ['code' => $v['code']],
                [
                    'name' => $v['name'],
                    'plate_number' => $v['plate_number'],
                    'vehicle_type' => $v['vehicle_type'],
                    'is_active' => true,
                ]
            );
        }

        $stores = [
            ['client_uuid' => 'seed-store-001', 'code' => 'TOKO-001', 'qr_token' => 'MJ-TOKO-001-BAROKAH', 'name' => 'Toko Barokah Leles', 'owner_name' => 'H. Asep', 'phone' => '0813-2011-4401', 'address' => 'Jl. Raya Leles No. 45, Garut', 'deposit_balance' => 25000],
            ['client_uuid' => 'seed-store-002', 'code' => 'TOKO-002', 'qr_token' => 'MJ-TOKO-002-ENOK', 'name' => 'Warung Hj. Enok', 'owner_name' => 'Hj. Enok', 'phone' => '0812-2099-1122', 'address' => 'Pasar Baru Leles Blok B No. 7', 'deposit_balance' => 0],
            ['client_uuid' => 'seed-store-003', 'code' => 'TOKO-003', 'qr_token' => 'MJ-TOKO-003-MANDIRI', 'name' => 'Minimarket Mandiri Kadungora', 'owner_name' => 'Kang Budi', 'phone' => '0852-2288-9001', 'address' => 'Jl. Kadungora Km. 3, Garut', 'deposit_balance' => 50000],
            ['client_uuid' => 'seed-store-004', 'code' => 'TOKO-004', 'qr_token' => 'MJ-TOKO-004-REZEKI', 'name' => 'Toko Sumber Rezeki', 'owner_name' => 'Ibu Yati', 'phone' => '0878-2311-5504', 'address' => 'Kp. Salamnunggal, Leles, Garut', 'deposit_balance' => 0],
            ['client_uuid' => 'seed-store-005', 'code' => 'TOKO-005', 'qr_token' => 'MJ-TOKO-005-GROSIRJAYA', 'name' => 'Grosir Jaya Garut', 'owner_name' => 'Pak Hendra', 'phone' => '0811-2244-7788', 'address' => 'Jl. Ahmad Yani No. 112, Garut Kota', 'deposit_balance' => 0],
        ];
        $storeIds = [];
        foreach ($stores as $s) {
            $model = Store::updateOrCreate(
                ['code' => $s['code']],
                [
                    'client_uuid' => $s['client_uuid'],
                    'qr_token' => $s['qr_token'],
                    'name' => $s['name'],
                    'owner_name' => $s['owner_name'],
                    'phone' => $s['phone'],
                    'address' => $s['address'],
                    'deposit_balance' => $s['deposit_balance'],
                    'is_active' => true,
                ]
            );
            $storeIds[$s['code']] = $model->id;
        }

        StoreProductPrice::updateOrCreate(
            ['store_id' => $storeIds['TOKO-003'], 'product_id' => $productIds['PRD-01']],
            ['sell_price_pak' => 4200]
        );
        StoreProductPrice::updateOrCreate(
            ['store_id' => $storeIds['TOKO-005'], 'product_id' => $productIds['PRD-04']],
            ['sell_price_pak' => 8500]
        );

        $aliases = [
            ['warehouse_code' => 'GDG-02', 'product_code' => 'PRD-01', 'raw' => 'BSRG PDS 100G'],
            ['warehouse_code' => 'GDG-02', 'product_code' => 'PRD-02', 'raw' => 'MKRNI BNTT KJU'],
            ['warehouse_code' => 'GDG-01', 'product_code' => 'PRD-03', 'raw' => 'KRP KCA ORI'],
            ['warehouse_code' => 'GDG-01', 'product_code' => 'PRD-05', 'raw' => 'KCG ATM GRH'],
            ['warehouse_code' => 'GDG-03', 'product_code' => 'PRD-04', 'raw' => 'WFR CKLT MINI'],
        ];
        foreach ($aliases as $al) {
            $norm = mb_strtolower(trim((string) preg_replace('/\s+/u', ' ', $al['raw'])), 'UTF-8');
            ProductAlias::updateOrCreate(
                [
                    'warehouse_id' => $warehouseIds[$al['warehouse_code']],
                    'normalized_alias' => $norm,
                ],
                [
                    'raw_alias' => $al['raw'],
                    'product_id' => $productIds[$al['product_code']],
                    'created_at' => now(),
                ]
            );
        }
    }
}
