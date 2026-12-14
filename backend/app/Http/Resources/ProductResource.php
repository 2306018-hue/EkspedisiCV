<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ProductResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $isBos = $request->user()?->isBos() ?? false;

        $data = [
            'id' => $this->id,
            'warehouse_id' => $this->warehouse_id,
            'code' => $this->code,
            'name' => $this->name,
            'description' => $this->description,
            'pak_per_bal' => (int) $this->pak_per_bal,
            'pak_per_dus' => $this->pak_per_dus !== null ? (int) $this->pak_per_dus : null,
            'default_sell_price_pak' => (int) $this->default_sell_price_pak,
            'image_path' => $this->image_path,
            'image_url' => $this->image_path ? asset('storage/' . $this->image_path) : null,
            'is_active' => (bool) $this->is_active,
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];

        if ($isBos) {
            $data['default_modal_pak'] = $this->default_modal_pak !== null ? (int) $this->default_modal_pak : null;
        }

        return $data;
    }
}
