<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'client_uuid',
    'trip_id',
    'warehouse_id',
    'invoice_no',
    'source_type',
    'photo_path',
    'total_cost',
    'paid_amount',
    'payment_status',
    'bs_origin_total',
    'bs_credit_actual',
    'bs_variance',
    'purchased_at',
    'created_by',
])]
class WarehousePurchase extends Model
{
    protected $casts = [
        'trip_id' => 'integer',
        'warehouse_id' => 'integer',
        'total_cost' => 'integer',
        'paid_amount' => 'integer',
        'bs_origin_total' => 'integer',
        'bs_credit_actual' => 'integer',
        'bs_variance' => 'integer',
        'purchased_at' => 'datetime',
        'created_by' => 'integer',
    ];

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
    }

    public function warehouse(): BelongsTo
    {
        return $this->belongsTo(Warehouse::class);
    }

    public function items(): HasMany
    {
        return $this->hasMany(WarehousePurchaseItem::class, 'purchase_id');
    }
}
