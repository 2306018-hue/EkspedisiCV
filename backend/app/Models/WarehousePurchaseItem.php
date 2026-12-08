<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'purchase_id',
    'product_id',
    'vehicle_id',
    'qty_bal',
    'qty_pak_remainder',
    'qty_pak_total',
    'unit_cost_pak',
    'subtotal_cost',
])]
class WarehousePurchaseItem extends Model
{
    public $timestamps = false;

    protected $casts = [
        'purchase_id' => 'integer',
        'product_id' => 'integer',
        'vehicle_id' => 'integer',
        'qty_bal' => 'integer',
        'qty_pak_remainder' => 'integer',
        'qty_pak_total' => 'integer',
        'unit_cost_pak' => 'integer',
        'subtotal_cost' => 'integer',
    ];

    public function purchase(): BelongsTo
    {
        return $this->belongsTo(WarehousePurchase::class, 'purchase_id');
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }

    public function vehicle(): BelongsTo
    {
        return $this->belongsTo(Vehicle::class);
    }
}
