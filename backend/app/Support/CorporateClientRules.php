<?php

namespace App\Support;

use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/** The company's requisites, as the admin form and the invite registration both ask for them. */
class CorporateClientRules
{
    /** @param array $extra more rules checked in the same pass, so every wrong field shows at once */
    public static function validate(Request $request, ?int $currentId = null, bool $withNote = true, array $extra = []): array
    {
        $request->merge([
            'identification_code' => preg_replace('/\D/', '', (string) $request->input('identification_code')),
        ]);

        $rules = [
            'name' => ['required', 'string', 'min:2', 'max:200'],
            'legal_form' => ['required', 'string', 'max:40'],
            'identification_code' => ['required', 'regex:/^\d{9,11}$/', Rule::unique('corporate_clients', 'identification_code')->ignore($currentId)],
            'legal_address' => ['required', 'string', 'max:255'],
            'actual_address' => ['required', 'string', 'max:255'],
            'bank_name' => ['required', 'string', 'max:120'],
            'bank_code' => ['required', 'string', 'max:20'],
            'bank_account' => ['required', 'string', 'max:40'],
            'contact' => ['required', 'string', 'max:160'],
            'phone' => ['required', 'string', 'max:32'],
            'email' => ['required', 'email', 'max:160', Rule::unique('corporate_clients', 'email')->ignore($currentId)],
            'website' => ['nullable', 'url', 'max:200'],
            'vat_payer' => ['required', 'boolean'],
        ];
        if ($withNote) {
            $rules['note'] = ['nullable', 'string', 'max:2000'];
        }

        return $request->validate($rules + $extra);
    }
}
