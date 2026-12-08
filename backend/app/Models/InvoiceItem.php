<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'invoice_id',
    'product_id',
    'qty_bal',
    'qty_pak_remainder',
    'qty_pak_total',
    'sell_price_pak',
    'subtotal',
])]
class InvoiceItem extends Model
{
    public $timestamps = false;

    protected $casts = [
        'invoice_id' => 'integer',
        'product_id' => 'integer',
        'qty_bal' => 'integer',
        'qty_pak_remainder' => 'integer',
        'qty_pak_total' => 'integer',
        'sell_price_pak' => 'integer',
        'subtotal' => 'integer',
    ];

    public function invoice(): BelongsTo
    {
        return $this->belongsTo(Invoice::class);
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }

    public function allocations(): HasMany
    {
        return $this->hasMany(InvoiceItemAllocation::class);
    }
}
