<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'trip_id',
    'from_vehicle_id',
    'to_vehicle_id',
    'product_id',
    'qty_pak',
    'unit_cost_pak',
    'notes',
    'created_by',
    'created_at',
])]
class StockTransfer extends Model
{
    public const UPDATED_AT = null;

    protected $casts = [
        'trip_id' => 'integer',
        'from_vehicle_id' => 'integer',
        'to_vehicle_id' => 'integer',
        'product_id' => 'integer',
        'qty_pak' => 'integer',
        'unit_cost_pak' => 'integer',
        'created_by' => 'integer',
        'created_at' => 'datetime',
    ];

    public function fromVehicle(): BelongsTo
    {
        return $this->belongsTo(Vehicle::class, 'from_vehicle_id');
    }

    public function toVehicle(): BelongsTo
    {
        return $this->belongsTo(Vehicle::class, 'to_vehicle_id');
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }
}
