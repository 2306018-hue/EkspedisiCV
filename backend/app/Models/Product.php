<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'warehouse_id',
    'code',
    'name',
    'description',
    'pak_per_bal',
    'pak_per_dus',
    'default_modal_pak',
    'default_sell_price_pak',
    'image_path',
    'is_active',
])]
class Product extends Model
{
    protected $casts = [
        'warehouse_id' => 'integer',
        'pak_per_bal' => 'integer',
        'pak_per_dus' => 'integer',
        'default_modal_pak' => 'integer',
        'default_sell_price_pak' => 'integer',
        'is_active' => 'boolean',
    ];

    public function warehouse(): BelongsTo
    {
        return $this->belongsTo(Warehouse::class);
    }

    public function storePrices(): HasMany
    {
        return $this->hasMany(StoreProductPrice::class);
    }
}
