<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class ReviseInvoiceRequest extends FormRequest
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
            'reason' => ['required', 'string', 'min:3', 'max:500'],
            'items' => ['required', 'array', 'min:1'],
            'items.*.product_id' => ['nullable', 'integer'],
            'items.*.product_code' => ['nullable', 'string', 'max:50'],
            'items.*.qty_bal' => ['nullable', 'integer', 'min:0'],
            'items.*.qty_pak_remainder' => ['nullable', 'integer', 'min:0'],
            'items.*.qty_pak_total' => ['nullable', 'integer', 'min:1'],
            'items.*.sell_price_pak' => ['nullable', 'integer', 'min:0'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'reason.required' => 'Alasan revisi nota wajib diisi.',
            'items.required' => 'Barang hasil revisi wajib diisi.',
        ];
    }
}
