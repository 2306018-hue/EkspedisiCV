<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'actor_id',
    'action',
    'target_type',
    'target_id',
    'reason',
    'before_json',
    'after_json',
    'device_id',
    'created_at',
])]
class AuditLog extends Model
{
    public const UPDATED_AT = null;

    protected $casts = [
        'actor_id' => 'integer',
        'target_id' => 'integer',
        'before_json' => 'array',
        'after_json' => 'array',
        'created_at' => 'datetime',
    ];

    public function actor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'actor_id');
    }
}
