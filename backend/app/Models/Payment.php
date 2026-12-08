<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'trip_id',
    'store_id',
    'visit_id',
    'invoice_id',
    'method',
    'payment_scope',
    'amount',
    'cash_received',
    'change_amount',
    'validation_status',
    'created_by',
])]
class Payment extends Model
{
    protected $casts = [
        'trip_id' => 'integer',
        'store_id' => 'integer',
        'visit_id' => 'integer',
        'invoice_id' => 'integer',
        'amount' => 'integer',
        'cash_received' => 'integer',
        'change_amount' => 'integer',
        'created_by' => 'integer',
    ];

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
    }

    public function store(): BelongsTo
    {
        return $this->belongsTo(Store::class);
    }

    public function invoice(): BelongsTo
    {
        return $this->belongsTo(Invoice::class);
    }
}
