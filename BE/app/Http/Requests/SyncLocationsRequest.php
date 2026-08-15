<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class SyncLocationsRequest extends FormRequest
{
    public function authorize(): bool { return true; }

    public function rules(): array
    {
        return [
            'expedition_id' => ['required', 'integer', 'exists:expeditions,id'],
            'locations' => ['required', 'array', 'min:1', 'max:500'],
            'locations.*.latitude' => ['required', 'numeric', 'between:-90,90'],
            'locations.*.longitude' => ['required', 'numeric', 'between:-180,180'],
            'locations.*.accuracy' => ['nullable', 'numeric', 'min:0'],
            'locations.*.recorded_at' => ['required', 'date'],
        ];
    }
}
