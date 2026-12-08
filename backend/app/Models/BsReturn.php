<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'client_uuid',
    'trip_id',
    'store_id',
    'visit_id',
    'invoice_id',
    'total_bs_value',
    'deducted_to_invoice',
    'excess_to_deposit',
    'created_by',
    'created_at',
])]
class BsReturn extends Model
{
    public const UPDATED_AT = null;

    protected $casts = [
        'trip_id' => 'integer',
        'store_id' => 'integer',
        'visit_id' => 'integer',
        'invoice_id' => 'integer',
        'total_bs_value' => 'integer',
        'deducted_to_invoice' => 'integer',
        'excess_to_deposit' => 'integer',
        'created_by' => 'integer',
        'created_at' => 'datetime',
    ];

    public function items(): HasMany
    {
        return $this->hasMany(BsReturnItem::class);
    }

    public function store(): BelongsTo
    {
        return $this->belongsTo(Store::class);
    }
}
