<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class MissingAlertRequest extends FormRequest
{
    public function authorize(): bool { return true; }

    public function rules(): array
    {
        return [
            'expedition_id' => ['required', 'integer', 'exists:expeditions,id'],
            'missing_user_id' => ['required', 'integer', 'exists:users,id'],
            'last_latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'last_longitude' => ['nullable', 'numeric', 'between:-180,180'],
            'last_detected_at' => ['nullable', 'date'],
            'severity' => ['nullable', 'in:warning,critical'],
            'notes' => ['nullable', 'string', 'max:2000'],
        ];
    }
}
