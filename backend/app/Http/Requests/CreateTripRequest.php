<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class CreateTripRequest extends FormRequest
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
            'trip_code' => ['nullable', 'string', 'max:60'],
            'opening_cash' => ['nullable', 'integer', 'min:0'],
            'primary_device_id' => ['nullable', 'string', 'max:100'],
            'vehicles' => ['required', 'array', 'min:1'],
            'vehicles.*.vehicle_id' => ['nullable', 'integer'],
            'vehicles.*.vehicle_code' => ['nullable', 'string', 'max:50'],
            'vehicles.*.deduction_priority' => ['required', 'integer', 'min:1'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'vehicles.required' => 'Armada mobil perjalanan wajib dipilih.',
            'vehicles.min' => 'Minimal pilih 1 armada mobil.',
        ];
    }
}
