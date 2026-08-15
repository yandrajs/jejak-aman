<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class SyncContactsRequest extends FormRequest
{
    public function authorize(): bool { return true; }

    public function rules(): array
    {
        return [
            'expedition_id' => ['required', 'integer', 'exists:expeditions,id'],
            'contacts' => ['required', 'array', 'min:1', 'max:500'],
            'contacts.*.device_id' => ['required', 'string', 'max:120'],
            'contacts.*.detected_at' => ['required', 'date'],
            'contacts.*.rssi' => ['nullable', 'integer', 'between:-150,0'],
        ];
    }
}
