<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'invoice_item_id',
    'vehicle_id',
    'qty_pak',
    'unit_cost_pak',
])]
class InvoiceItemAllocation extends Model
{
    public $timestamps = false;

    protected $casts = [
        'invoice_item_id' => 'integer',
        'vehicle_id' => 'integer',
        'qty_pak' => 'integer',
        'unit_cost_pak' => 'integer',
    ];

    public function invoiceItem(): BelongsTo
    {
        return $this->belongsTo(InvoiceItem::class);
    }

    public function vehicle(): BelongsTo
    {
        return $this->belongsTo(Vehicle::class);
    }
}
