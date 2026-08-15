<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class CheckoutRequest extends FormRequest
{
    public function authorize(): bool { return true; }

    public function rules(): array
    {
        return [
            'expedition_id' => ['required', 'integer', 'exists:expeditions,id'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ];
    }
}
