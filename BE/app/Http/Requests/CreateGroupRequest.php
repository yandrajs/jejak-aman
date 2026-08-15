<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class CreateGroupRequest extends FormRequest
{
    public function authorize(): bool { return true; }

    public function rules(): array
    {
        return [
            'expedition_id' => ['required', 'integer', 'exists:expeditions,id'],
            'name' => ['required', 'string', 'max:100'],
            'member_limit' => ['nullable', 'integer', 'min:1', 'max:50'],
        ];
    }
}
