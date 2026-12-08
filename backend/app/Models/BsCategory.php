<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'code',
    'name',
    'default_warehouse_id',
    'deduction_value',
    'is_active',
])]
class BsCategory extends Model
{
    protected $casts = [
        'default_warehouse_id' => 'integer',
        'deduction_value' => 'integer',
        'is_active' => 'boolean',
    ];

    public function defaultWarehouse(): BelongsTo
    {
        return $this->belongsTo(Warehouse::class, 'default_warehouse_id');
    }
}
