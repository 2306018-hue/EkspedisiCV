<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable([
    'code',
    'name',
    'plate_number',
    'vehicle_type',
    'is_active',
])]
class Vehicle extends Model
{
    protected $casts = [
        'is_active' => 'boolean',
    ];
}
