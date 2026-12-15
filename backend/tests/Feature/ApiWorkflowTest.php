<?php

namespace Tests\Feature;

use App\Models\Invoice;
use App\Models\Product;
use App\Models\StockMutation;
use App\Models\Store;
use App\Models\Trip;
use App\Models\TripClosing;
use App\Models\User;
use App\Models\Vehicle;
use App\Models\Warehouse;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class ApiWorkflowTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(DatabaseSeeder::class);
    }

    public function test_rbac_kru_cannot_access_bos_endpoints_and_modal_is_stripped(): void
    {
        $loginKru = $this->postJson('/api/v1/auth/login', [
            'username' => 'kru',
            'password' => 'kru123',
            'device_id' => 'device-kru-1',
        ]);

        $loginKru->assertOk()
            ->assertHeader('X-RateLimit-Limit', 10);
        $token = $loginKru->json('data.token');

        $boot = $this->withToken($token)->getJson('/api/v1/master/bootstrap');
        $boot->assertOk();
        $products = $boot->json('data.products');
        $this->assertNotEmpty($products);
        $this->assertArrayNotHasKey('default_modal_pak', $products[0]);
        $this->assertArrayHasKey('description', $products[0]);
        $this->assertNotEmpty($products[0]['description']);

        // Kru blocked from Bos-only endpoints
        $this->withToken($token)
            ->postJson('/api/v1/warehouses', ['code' => 'GDG-X', 'name' => 'X'])
            ->assertStatus(403)
            ->assertJsonPath('code', 'FORBIDDEN_ROLE');

        $this->withToken($token)
            ->getJson('/api/v1/bank-transfers')
            ->assertStatus(403);
    }

    public function test_trip_sequential_deduction_idempotency_and_primary_writer_guard(): void
    {
        $bos = User::where('username', 'bos')->firstOrFail();
        $kru = User::where('username', 'kru')->firstOrFail();

        $bosToken = $bos->createToken('device-bos')->plainTextToken;
        $kruToken = $kru->createToken('device-kru')->plainTextToken;

        $warehouse = Warehouse::firstOrFail();
        $product = Product::where('code', 'PRD-01')->firstOrFail();
        $v1 = Vehicle::where('code', 'MBL-01')->firstOrFail();
        $v2 = Vehicle::where('code', 'MBL-02')->firstOrFail();
        $store = Store::where('code', 'TOKO-001')->firstOrFail();

        // 1. Bos creates prep trip with 2 vehicles
        $tripResp = $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/trips', [
                'client_uuid' => (string) Str::uuid(),
                'opening_cash' => 100000,
                'primary_device_id' => 'device-kru-main',
                'vehicles' => [
                    ['vehicle_id' => $v1->id, 'deduction_priority' => 1],
                    ['vehicle_id' => $v2->id, 'deduction_priority' => 2],
                ],
            ]);
        $tripResp->assertCreated();
        $tripId = $tripResp->json('data.id');

        // 2. Bos allocates 5 Pak to V1 and 10 Pak to V2
        $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/warehouse-purchases', [
                'client_uuid' => (string) Str::uuid(),
                'trip_id' => $tripId,
                'warehouse_id' => $warehouse->id,
                'items' => [
                    [
                        'product_id' => $product->id,
                        'vehicle_id' => $v1->id,
                        'qty_pak_total' => 5,
                        'unit_cost_pak' => 3500,
                    ],
                    [
                        'product_id' => $product->id,
                        'vehicle_id' => $v2->id,
                        'qty_pak_total' => 10,
                        'unit_cost_pak' => 3600,
                    ],
                ],
            ])
            ->assertCreated();

        // 3. Bos activates trip locked to 'device-kru-main'
        $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson("/api/v1/trips/{$tripId}/activate", [
                'primary_device_id' => 'device-kru-main',
            ])
            ->assertOk();

        // Switch from Bos token to Kru token cleanly inside single PHPUnit process
        $this->app['auth']->forgetGuards();

        // 4. Unauthorized device rejected with 409 Conflict (TC-24)
        $this->withToken($kruToken)
            ->withHeader('X-Device-Id', 'device-intruder')
            ->postJson('/api/v1/pos/checkout', [
                'client_uuid' => (string) Str::uuid(),
                'trip_id' => $tripId,
                'store_id' => $store->id,
                'payment_method' => 'cash',
                'cash_received' => 50000,
                'items' => [
                    ['product_id' => $product->id, 'qty_pak_total' => 2],
                ],
            ])
            ->assertStatus(409)
            ->assertJsonPath('code', 'PRIMARY_WRITER_CONFLICT');

        // 5. DB::transaction rollback on insufficient fleet stock (TC-12)
        $beforeInvoices = Invoice::count();
        $this->withToken($kruToken)
            ->withHeader('X-Device-Id', 'device-kru-main')
            ->postJson('/api/v1/pos/checkout', [
                'client_uuid' => (string) Str::uuid(),
                'trip_id' => $tripId,
                'store_id' => $store->id,
                'payment_method' => 'cash',
                'cash_received' => 999999,
                'items' => [
                    ['product_id' => $product->id, 'qty_pak_total' => 99],
                ],
            ])
            ->assertStatus(422)
            ->assertJsonPath('code', 'INSUFFICIENT_FLEET_STOCK');
        $this->assertSame($beforeInvoices, Invoice::count());

        // 6. Authorized device buys 8 Pak -> sequential 5 from V1 + 3 from V2 (TC-09) + Idempotency TC-23
        $invUuid = (string) Str::uuid();
        $payload = [
            'client_uuid' => $invUuid,
            'trip_id' => $tripId,
            'store_id' => $store->id,
            'payment_method' => 'cash',
            'cash_received' => 50000,
            'items' => [
                ['product_id' => $product->id, 'qty_pak_total' => 8],
            ],
        ];

        $first = $this->withToken($kruToken)
            ->withHeader('X-Device-Id', 'device-kru-main')
            ->withHeader('Idempotency-Key', $invUuid)
            ->postJson('/api/v1/pos/checkout', $payload);
        $first->assertCreated();
        $this->assertArrayNotHasKey('unit_cost_pak', $first->json('data.items.0.allocations.0'));
        $this->assertSame(5, $first->json('data.items.0.allocations.0.qty_pak'));
        $this->assertSame(3, $first->json('data.items.0.allocations.1.qty_pak'));

        // Retry identical Idempotency-Key -> replay without duplicate invoice or stock mutation
        $replay = $this->withToken($kruToken)
            ->withHeader('X-Device-Id', 'device-kru-main')
            ->withHeader('Idempotency-Key', $invUuid)
            ->postJson('/api/v1/pos/checkout', $payload);
        $replay->assertCreated()->assertJsonPath('idempotent_replay', true);
        $this->assertSame(1, Invoice::where('client_uuid', $invUuid)->count());
    }

    public function test_ocr_photo_gate_trip_close_lock_and_post_closing_settlement(): void
    {
        Storage::fake('public');

        $bos = User::where('username', 'bos')->firstOrFail();
        $bosToken = $bos->createToken('device-bos')->plainTextToken;
        $warehouse = Warehouse::firstOrFail();
        $product = Product::where('code', 'PRD-01')->firstOrFail();
        $vehicle = Vehicle::where('code', 'MBL-01')->firstOrFail();
        $store = Store::where('code', 'TOKO-001')->firstOrFail();

        $tripUuid = (string) Str::uuid();
        $tripId = $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/trips', [
                'client_uuid' => $tripUuid,
                'opening_cash' => 0,
                'vehicles' => [['vehicle_id' => $vehicle->id, 'deduction_priority' => 1]],
            ])
            ->assertCreated()
            ->json('data.id');

        // Empty prep trip (0 Pak) cannot be activated before loading stock
        $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson("/api/v1/trips/{$tripId}/activate", ['primary_device_id' => 'device-bos'])
            ->assertStatus(422)
            ->assertJsonPath('code', 'EMPTY_TRIP_STOCK');

        // TC-25: Finalizing OCR without uploaded photo_path fails
        $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/ocr/finalize', [
                'trip_id' => $tripId,
                'warehouse_id' => $warehouse->id,
                'items' => [
                    [
                        'product_id' => $product->id,
                        'vehicle_id' => $vehicle->id,
                        'qty_pak_total' => 20,
                        'unit_cost_pak' => 3500,
                    ],
                ],
            ])
            ->assertStatus(422);

        // Upload valid photo then finalize OCR
        $upload = $this->withToken($bosToken)
            ->post('/api/v1/ocr/upload-photo', [
                'photo' => UploadedFile::fake()->image('nota_gudang.png', 200, 200),
            ]);
        $upload->assertCreated();
        $photoPath = $upload->json('data.photo_path');

        $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/ocr/finalize', [
                'client_uuid' => (string) Str::uuid(),
                'trip_id' => $tripId,
                'warehouse_id' => $warehouse->id,
                'photo_path' => $photoPath,
                'items' => [
                    [
                        'product_id' => $product->id,
                        'vehicle_id' => $vehicle->id,
                        'qty_pak_total' => 20,
                        'unit_cost_pak' => 3500,
                    ],
                ],
            ])
            ->assertCreated();

        $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson("/api/v1/trips/{$tripId}/activate", ['primary_device_id' => 'device-bos'])
            ->assertOk();

        // Unpaid credit invoice created in Trip 1
        $invoiceId = $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/pos/checkout', [
                'client_uuid' => (string) Str::uuid(),
                'trip_id' => $tripId,
                'store_id' => $store->id,
                'payment_method' => 'unpaid',
                'due_date' => now()->addDays(7)->toDateString(),
                'items' => [
                    ['product_id' => $product->id, 'qty_pak_total' => 10, 'sell_price_pak' => 4500],
                ],
            ])
            ->assertCreated()
            ->json('data.id');

        // Close Trip 1 (TC-20)
        $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson("/api/v1/trips/{$tripId}/close", [
                'crew_commission' => 15000,
                'reconciliation_note' => 'Tutup trip uji coba',
            ])
            ->assertOk();

        $closingSnapshotBefore = TripClosing::where('trip_id', $tripId)->firstOrFail()->kas_wajib_setor;
        $this->assertSame(0, $closingSnapshotBefore);

        // Closed trip rejects new mutations (TC-20)
        $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/expenses', [
                'client_uuid' => (string) Str::uuid(),
                'trip_id' => $tripId,
                'category' => 'Bensin',
                'description' => 'Harus ditolak',
                'amount' => 20000,
            ])
            ->assertStatus(422)
            ->assertJsonPath('code', 'TRIP_NOT_ACTIVE');

        // TC-21 + client_uuid sync resolution: open Trip 2 and pay receivable for closed Trip 1 via client_uuid
        $trip2Uuid = (string) Str::uuid();
        $trip2Id = $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/trips', [
                'client_uuid' => $trip2Uuid,
                'vehicles' => [['vehicle_id' => $vehicle->id, 'deduction_priority' => 1]],
            ])
            ->assertCreated()
            ->json('data.id');
        $this->withToken($bosToken)
            ->postJson("/api/v1/trips/{$trip2Id}/activate", ['primary_device_id' => 'device-bos'])
            ->assertOk();

        $invUuid = Invoice::findOrFail($invoiceId)->client_uuid;
        $syncResp = $this->withToken($bosToken)
            ->withHeader('X-Device-Id', 'device-bos')
            ->postJson('/api/v1/sync/push', [
                'operations' => [
                    [
                        'client_uuid' => (string) Str::uuid(),
                        'target_table' => 'payments',
                        'operation' => 'create',
                        'payload' => [
                            'trip_client_uuid' => $trip2Uuid,
                            'invoice_client_uuid' => $invUuid,
                            'method' => 'cash',
                            'amount' => 45000,
                            'cash_received' => 45000,
                        ],
                    ],
                ],
            ]);
        $syncResp->assertOk()->assertJsonPath('data.synced_count', 1);

        // Old closed trip kas_wajib_setor remains intact (TC-21) while invoice is now paid!
        $this->assertSame($closingSnapshotBefore, TripClosing::where('trip_id', $tripId)->firstOrFail()->kas_wajib_setor);
        $this->assertSame('paid', Invoice::findOrFail($invoiceId)->payment_status);
        $this->assertGreaterThan(0, StockMutation::where('trip_id', $trip2Id)->where('type', 'carry_over')->sum('qty_pak'));

        // Verify Master Data CRUD sync via /api/v1/sync/push (Bos succeeds, Kru rejected)
        $masterSyncBos = $this->withToken($bosToken)
            ->postJson('/api/v1/sync/push', [
                'operations' => [
                    [
                        'client_uuid' => (string) Str::uuid(),
                        'target_table' => 'vehicles',
                        'operation' => 'upsert',
                        'payload' => [
                            'code' => 'MBL-09',
                            'name' => 'Mobil 9 (Box Baru)',
                            'plate_number' => 'Z 9009 XX',
                            'vehicle_type' => 'Truk Engkel',
                            'is_active' => true,
                        ],
                    ],
                ],
            ]);
        $masterSyncBos->assertOk()->assertJsonPath('data.synced_count', 1);
        $this->assertDatabaseHas('vehicles', ['code' => 'MBL-09', 'vehicle_type' => 'Truk Engkel']);

        $kru = User::where('username', 'kru')->firstOrFail();
        $kruToken = $kru->createToken('kru-dev')->plainTextToken;
        $this->app['auth']->forgetGuards();

        $masterSyncKru = $this->withToken($kruToken)
            ->postJson('/api/v1/sync/push', [
                'operations' => [
                    [
                        'client_uuid' => (string) Str::uuid(),
                        'target_table' => 'vehicles',
                        'operation' => 'upsert',
                        'payload' => ['code' => 'MBL-HACK', 'name' => 'Illegal'],
                    ],
                ],
            ]);
        $masterSyncKru->assertOk()->assertJsonPath('data.failed_count', 1);
        $this->assertDatabaseMissing('vehicles', ['code' => 'MBL-HACK']);
    }

    public function test_bos_uploads_product_photo_visible_to_kru_and_kru_upload_forbidden(): void
    {
        Storage::fake('public');

        $bos = User::where('username', 'bos')->firstOrFail();
        $bosToken = $bos->createToken('bos-photo-test')->plainTextToken;
        $product = Product::firstOrFail();

        $upload = $this->withToken($bosToken)
            ->post('/api/v1/products/upload-photo', [
                'product_code' => $product->code,
                'photo' => UploadedFile::fake()->image('kemasan_snack.jpg', 300, 300),
            ]);

        $upload->assertCreated()
            ->assertJsonStructure(['data' => ['image_path', 'image_url']]);

        $imagePath = $upload->json('data.image_path');
        $imageUrl = $upload->json('data.image_url');
        $this->assertNotEmpty($imagePath);
        $this->assertNotEmpty($imageUrl);
        Storage::disk('public')->assertExists($imagePath);

        $product->refresh();
        $this->assertSame($imagePath, $product->image_path);

        // Switch to Kru token and verify Kru can see image_url in /master/bootstrap
        // while default_modal_pak remains strictly hidden, and Kru upload is forbidden (403).
        $kru = User::where('username', 'kru')->firstOrFail();
        $kruToken = $kru->createToken('kru-photo-test')->plainTextToken;
        $this->app['auth']->forgetGuards();

        $bootstrap = $this->withToken($kruToken)
            ->getJson('/api/v1/master/bootstrap')
            ->assertOk();

        $products = $bootstrap->json('data.products');
        $matched = collect($products)->firstWhere('code', $product->code);
        $this->assertNotNull($matched);
        $this->assertSame($imageUrl, $matched['image_url']);
        $this->assertArrayNotHasKey('default_modal_pak', $matched);

        $kruUpload = $this->withToken($kruToken)
            ->post('/api/v1/products/upload-photo', [
                'product_code' => $product->code,
                'photo' => UploadedFile::fake()->image('ilegal.jpg', 200, 200),
            ]);
        $kruUpload->assertStatus(403)
            ->assertJsonPath('code', 'FORBIDDEN_ROLE');
    }
}
