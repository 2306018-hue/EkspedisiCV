<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class PosCheckoutRequest extends FormRequest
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
            'store_id' => ['nullable', 'integer'],
            'store_client_uuid' => ['nullable', 'string', 'max:36'],
            'visit_id' => ['nullable', 'integer'],
            'visit_client_uuid' => ['nullable', 'string', 'max:36'],
            'entry_method' => ['nullable', 'in:qr_scan,manual_code'],
            'manual_code_reason' => ['nullable', 'string', 'max:255'],
            'arrears_override_reason' => ['nullable', 'string', 'max:500'],
            'payment_method' => ['required', 'in:cash,bank_transfer,unpaid'],
            'cash_received' => ['nullable', 'integer', 'min:0'],
            'paid_amount' => ['nullable', 'integer', 'min:0'],
            'deposit_used' => ['nullable', 'integer', 'min:0'],
            'due_date' => ['nullable', 'date'],
            'items' => ['required', 'array', 'min:1'],
            'items.*.product_id' => ['nullable', 'integer'],
            'items.*.product_code' => ['nullable', 'string', 'max:50'],
            'items.*.qty_bal' => ['nullable', 'integer', 'min:0'],
            'items.*.qty_pak_remainder' => ['nullable', 'integer', 'min:0'],
            'items.*.qty_pak_total' => ['nullable', 'integer', 'min:1'],
            'items.*.sell_price_pak' => ['nullable', 'integer', 'min:0'],
            'bs_items' => ['nullable', 'array'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'payment_method.required' => 'Metode pembayaran wajib dipilih.',
            'items.required' => 'Keranjang belanja tidak boleh kosong.',
        ];
    }
}
