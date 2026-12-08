<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'code',
    'name',
    'address',
    'phone',
    'payable_balance',
    'is_active',
])]
class Warehouse extends Model
{
    protected $casts = [
        'payable_balance' => 'integer',
        'is_active' => 'boolean',
    ];

    public function products(): HasMany
    {
        return $this->hasMany(Product::class);
    }

    public function bsCategories(): HasMany
    {
        return $this->hasMany(BsCategory::class, 'default_warehouse_id');
    }

    public function purchases(): HasMany
    {
        return $this->hasMany(WarehousePurchase::class);
    }

    public function aliases(): HasMany
    {
        return $this->hasMany(ProductAlias::class);
    }
}
