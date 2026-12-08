<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'trip_id',
    'opening_cash',
    'cash_new_invoices',
    'cash_old_receivables',
    'total_expenses',
    'kas_wajib_setor',
    'gross_revenue',
    'total_hpp',
    'gross_profit',
    'bs_variance_total',
    'crew_commission',
    'net_profit',
    'reconciliation_note',
    'bs_recap_json',
    'closed_by',
    'closed_at',
])]
class TripClosing extends Model
{
    public $timestamps = false;

    protected $casts = [
        'trip_id' => 'integer',
        'opening_cash' => 'integer',
        'cash_new_invoices' => 'integer',
        'cash_old_receivables' => 'integer',
        'total_expenses' => 'integer',
        'kas_wajib_setor' => 'integer',
        'gross_revenue' => 'integer',
        'total_hpp' => 'integer',
        'gross_profit' => 'integer',
        'bs_variance_total' => 'integer',
        'crew_commission' => 'integer',
        'net_profit' => 'integer',
        'bs_recap_json' => 'array',
        'closed_by' => 'integer',
        'closed_at' => 'datetime',
    ];

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
    }
}
