<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'store_id',
    'trip_id',
    'direction',
    'amount',
    'reference_type',
    'reference_id',
    'created_at',
])]
class StoreDepositMutation extends Model
{
    public const UPDATED_AT = null;

    protected $casts = [
        'store_id' => 'integer',
        'trip_id' => 'integer',
        'amount' => 'integer',
        'reference_id' => 'integer',
        'created_at' => 'datetime',
    ];

    public function store(): BelongsTo
    {
        return $this->belongsTo(Store::class);
    }
}
