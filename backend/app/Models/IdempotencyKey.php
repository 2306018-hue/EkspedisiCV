<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable([
    'client_uuid',
    'user_id',
    'device_id',
    'endpoint',
    'http_method',
    'response_code',
    'response_body_json',
    'created_at',
])]
class IdempotencyKey extends Model
{
    public const UPDATED_AT = null;

    protected $primaryKey = 'client_uuid';

    public $incrementing = false;

    protected $keyType = 'string';

    protected $casts = [
        'user_id' => 'integer',
        'response_code' => 'integer',
        'response_body_json' => 'array',
        'created_at' => 'datetime',
    ];
}
