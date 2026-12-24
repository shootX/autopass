<?php

namespace App\Support;

use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/** The company's requisites, as the admin form and the invite registration both ask for them. */
class CorporateClientRules
{
    /** Legal forms a company picks from (owner, 2026-12-24); the short form is stored and printed on invoices. */
    public const LEGAL_FORMS = [
        'შპს' => 'შეზღუდული პასუხისმგებლობის საზოგადოება',
        'სს' => 'სააქციო საზოგადოება',
        'სპს' => 'სოლიდარული პასუხისმგებლობის საზოგადოება',
        'კს' => 'კომანდიტური საზოგადოება',
        'კოოპერატივი' => 'კოოპერატივი',
        'ი/მ' => 'ინდივიდუალური მეწარმე',
        'ააიპ' => 'არასამეწარმეო (არაკომერციული) იურიდიული პირი',
        'სსიპ' => 'საჯარო სამართლის იურიდიული პირი',
        'ფილიალი' => 'უცხოური საწარმოს ფილიალი',
    ];

    /** The list, plus a company's older free-text value so editing it does not force a change. */
    public static function legalForms(?string $current = null): array
    {
        $forms = self::LEGAL_FORMS;
        if (filled($current) && ! isset($forms[$current])) {
            $forms[$current] = $current;
        }

        return $forms;
    }

    /** @param array $extra more rules checked in the same pass, so every wrong field shows at once */
    public static function validate(Request $request, ?int $currentId = null, bool $withNote = true, array $extra = [], ?string $currentLegalForm = null): array
    {
        $request->merge([
            'identification_code' => preg_replace('/\D/', '', (string) $request->input('identification_code')),
        ]);

        $rules = [
            'name' => ['required', 'string', 'min:2', 'max:200'],
            'legal_form' => ['required', 'string', 'max:40', Rule::in(array_keys(self::legalForms($currentLegalForm)))],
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
