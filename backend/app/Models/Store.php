<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'client_uuid',
    'code',
    'name',
    'owner_name',
    'phone',
    'address',
    'qr_token',
    'deposit_balance',
    'is_active',
])]
class Store extends Model
{
    protected $casts = [
        'deposit_balance' => 'integer',
        'is_active' => 'boolean',
    ];

    public function specialPrices(): HasMany
    {
        return $this->hasMany(StoreProductPrice::class);
    }

    public function invoices(): HasMany
    {
        return $this->hasMany(Invoice::class);
    }
}
