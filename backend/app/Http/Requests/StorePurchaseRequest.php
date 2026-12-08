<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StorePurchaseRequest extends FormRequest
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
            'warehouse_id' => ['nullable', 'integer'],
            'warehouse_code' => ['nullable', 'string', 'max:50'],
            'invoice_no' => ['nullable', 'string', 'max:80'],
            'paid_amount' => ['nullable', 'integer', 'min:0'],
            'bs_origin_total' => ['nullable', 'integer', 'min:0'],
            'bs_credit_actual' => ['nullable', 'integer', 'min:0'],
            'obligation_override_reason' => ['nullable', 'string', 'max:500'],
            'items' => ['required', 'array', 'min:1'],
            'items.*.product_id' => ['nullable', 'integer'],
            'items.*.product_code' => ['nullable', 'string', 'max:50'],
            'items.*.vehicle_id' => ['nullable', 'integer'],
            'items.*.vehicle_code' => ['nullable', 'string', 'max:50'],
            'items.*.qty_bal' => ['nullable', 'integer', 'min:0'],
            'items.*.qty_pak_remainder' => ['nullable', 'integer', 'min:0'],
            'items.*.qty_pak_total' => ['nullable', 'integer', 'min:1'],
            'items.*.unit_cost_pak' => ['required', 'integer', 'min:0'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'items.required' => 'Daftar barang pembelian wajib diisi.',
            'items.min' => 'Minimal 1 barang pembelian.',
            'items.*.unit_cost_pak.required' => 'Harga beli per Pak wajib diisi.',
        ];
    }
}
