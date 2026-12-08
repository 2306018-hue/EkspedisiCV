<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'bs_return_id',
    'bs_category_id',
    'product_id',
    'warehouse_id',
    'qty_pak',
    'unit_value',
    'subtotal_value',
    'notes',
])]
class BsReturnItem extends Model
{
    public $timestamps = false;

    protected $casts = [
        'bs_return_id' => 'integer',
        'bs_category_id' => 'integer',
        'product_id' => 'integer',
        'warehouse_id' => 'integer',
        'qty_pak' => 'integer',
        'unit_value' => 'integer',
        'subtotal_value' => 'integer',
    ];

    public function category(): BelongsTo
    {
        return $this->belongsTo(BsCategory::class, 'bs_category_id');
    }

    public function warehouse(): BelongsTo
    {
        return $this->belongsTo(Warehouse::class);
    }
}
