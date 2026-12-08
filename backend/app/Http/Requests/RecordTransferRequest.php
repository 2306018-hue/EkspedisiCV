<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class RecordTransferRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'trip_id' => ['nullable', 'integer'],
            'trip_client_uuid' => ['nullable', 'string', 'max:36'],
            'from_vehicle_id' => ['nullable', 'integer'],
            'from_vehicle_code' => ['nullable', 'string', 'max:50'],
            'to_vehicle_id' => ['nullable', 'integer'],
            'to_vehicle_code' => ['nullable', 'string', 'max:50'],
            'product_id' => ['nullable', 'integer'],
            'product_code' => ['nullable', 'string', 'max:50'],
            'qty_pak' => ['required', 'integer', 'min:1'],
            'notes' => ['nullable', 'string', 'max:255'],
        ];
    }
}
