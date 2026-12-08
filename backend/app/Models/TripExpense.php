<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'trip_id',
    'category',
    'description',
    'amount',
    'created_by',
    'created_at',
])]
class TripExpense extends Model
{
    public const UPDATED_AT = null;

    protected $casts = [
        'trip_id' => 'integer',
        'amount' => 'integer',
        'created_by' => 'integer',
        'created_at' => 'datetime',
    ];

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
    }
}
