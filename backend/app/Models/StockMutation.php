<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'trip_id',
    'product_id',
    'vehicle_id',
    'direction',
    'type',
    'qty_pak',
    'unit_cost_pak',
    'reference_type',
    'reference_id',
    'reason',
    'created_by',
    'created_at',
])]
class StockMutation extends Model
{
    public const UPDATED_AT = null;

    protected $casts = [
        'trip_id' => 'integer',
        'product_id' => 'integer',
        'vehicle_id' => 'integer',
        'qty_pak' => 'integer',
        'unit_cost_pak' => 'integer',
        'reference_id' => 'integer',
        'created_by' => 'integer',
        'created_at' => 'datetime',
    ];

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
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
