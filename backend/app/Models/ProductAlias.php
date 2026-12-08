<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'warehouse_id',
    'raw_alias',
    'normalized_alias',
    'product_id',
    'created_at',
])]
class ProductAlias extends Model
{
    public const UPDATED_AT = null;

    protected $casts = [
        'warehouse_id' => 'integer',
        'product_id' => 'integer',
        'created_at' => 'datetime',
    ];

    public function warehouse(): BelongsTo
    {
        return $this->belongsTo(Warehouse::class);
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }
}
