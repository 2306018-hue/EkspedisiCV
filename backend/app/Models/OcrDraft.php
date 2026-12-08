<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'client_uuid',
    'trip_id',
    'warehouse_id',
    'invoice_no',
    'photo_path',
    'raw_ocr_text',
    'items_json',
    'status',
    'created_by',
])]
class OcrDraft extends Model
{
    protected $casts = [
        'trip_id' => 'integer',
        'warehouse_id' => 'integer',
        'items_json' => 'array',
        'created_by' => 'integer',
    ];

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
    }

    public function warehouse(): BelongsTo
    {
        return $this->belongsTo(Warehouse::class);
    }
}
