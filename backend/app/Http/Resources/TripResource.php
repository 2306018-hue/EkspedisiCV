<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class TripResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'client_uuid' => $this->client_uuid,
            'trip_code' => $this->trip_code,
            'status' => $this->status,
            'opening_cash' => (int) $this->opening_cash,
            'primary_device_id' => $this->primary_device_id,
            'started_at' => $this->started_at?->toIso8601String(),
            'closed_at' => $this->closed_at?->toIso8601String(),
            'vehicles' => $this->whenLoaded('tripVehicles', fn () => $this->tripVehicles->map(fn ($tv) => [
                'vehicle_id' => $tv->vehicle_id,
                'deduction_priority' => (int) $tv->deduction_priority,
                'code' => $tv->vehicle?->code,
                'name' => $tv->vehicle?->name,
                'plate_number' => $tv->vehicle?->plate_number,
                'vehicle_type' => $tv->vehicle?->vehicle_type,
            ])->values()),
        ];
    }
}
