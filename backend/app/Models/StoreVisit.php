<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'trip_id',
    'store_id',
    'visit_mode',
    'entry_method',
    'manual_code_reason',
    'arrears_override_reason',
    'started_at',
    'ended_at',
    'created_by',
])]
class StoreVisit extends Model
{
    public $timestamps = false;

    protected $casts = [
        'trip_id' => 'integer',
        'store_id' => 'integer',
        'started_at' => 'datetime',
        'ended_at' => 'datetime',
        'created_by' => 'integer',
    ];

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
    }

    public function store(): BelongsTo
    {
        return $this->belongsTo(Store::class);
    }
}
