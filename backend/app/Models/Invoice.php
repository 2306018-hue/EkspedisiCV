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
    'invoice_no',
    'gross_total',
    'bs_deduction_total',
    'deposit_used',
    'net_payable',
    'paid_amount',
    'cash_received',
    'change_amount',
    'payment_status',
    'due_date',
    'is_revised',
    'printed_at',
    'created_by',
])]
class Invoice extends Model
{
    protected $casts = [
        'trip_id' => 'integer',
        'store_id' => 'integer',
        'visit_id' => 'integer',
        'gross_total' => 'integer',
        'bs_deduction_total' => 'integer',
        'deposit_used' => 'integer',
        'net_payable' => 'integer',
        'paid_amount' => 'integer',
        'cash_received' => 'integer',
        'change_amount' => 'integer',
        'is_revised' => 'boolean',
        'due_date' => 'date',
        'printed_at' => 'datetime',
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

    public function visit(): BelongsTo
    {
        return $this->belongsTo(StoreVisit::class, 'visit_id');
    }

    public function items(): HasMany
    {
        return $this->hasMany(InvoiceItem::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class);
    }
}
