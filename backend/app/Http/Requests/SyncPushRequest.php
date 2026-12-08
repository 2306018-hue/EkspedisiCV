<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class SyncPushRequest extends FormRequest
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
            'operations' => ['required', 'array', 'min:1'],
            'operations.*.client_uuid' => ['required', 'string', 'max:36'],
            'operations.*.target_table' => ['required', 'string', 'max:80'],
            'operations.*.operation' => ['nullable', 'string', 'max:40'],
            'operations.*.payload' => ['required', 'array'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'operations.required' => 'Daftar antrean sinkronisasi tidak boleh kosong.',
        ];
    }
}
