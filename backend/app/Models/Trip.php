<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

#[Fillable([
    'client_uuid',
    'trip_code',
    'status',
    'opening_cash',
    'primary_device_id',
    'started_at',
    'closed_at',
    'created_by',
])]
class Trip extends Model
{
    protected $casts = [
        'opening_cash' => 'integer',
        'started_at' => 'datetime',
        'closed_at' => 'datetime',
        'created_by' => 'integer',
    ];

    public function tripVehicles(): HasMany
    {
        return $this->hasMany(TripVehicle::class)->orderBy('deduction_priority');
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'created_by');
    }

    public function closing(): HasOne
    {
        return $this->hasOne(TripClosing::class);
    }
}
