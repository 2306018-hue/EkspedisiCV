<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'trip_id',
    'vehicle_id',
    'deduction_priority',
])]
class TripVehicle extends Model
{
    public $timestamps = false;

    protected $casts = [
        'trip_id' => 'integer',
        'vehicle_id' => 'integer',
        'deduction_priority' => 'integer',
    ];

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
    }

    public function vehicle(): BelongsTo
    {
        return $this->belongsTo(Vehicle::class);
    }
}
