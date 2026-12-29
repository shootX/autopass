<?php

namespace App\Http\Controllers;

use App\Models\CorporateClient;
use App\Models\CorporateInvite;
use App\Services\CorporateInvites;
use App\Support\CorporateClientRules;
use Illuminate\Http\Request;

/** The page an invited company opens from its e-mail: requisites + password, then straight into its panel. */
class PartnerRegisterController extends Controller
{
    public function show(string $token)
    {
        $invite = CorporateInvite::findOpen($token);
        if (! $invite) {
            return response()->view('partner.register-invalid', [], 410);
        }

        return response()->view('partner.register', compact('invite', 'token'))
            ->header('Cache-Control', 'no-store')
            ->header('Referrer-Policy', 'no-referrer');
    }

    public function store(Request $request, string $token)
    {
        $invite = CorporateInvite::findOpen($token);
        if (! $invite) {
            return response()->view('partner.register-invalid', [], 410);
        }

        // The address is the invited one; the form cannot change it.
        $request->merge(['email' => $invite->email]);
        $data = CorporateClientRules::validate($request, null, false, [
            'password' => ['required', 'string', 'min:8', 'max:200', 'confirmed'],
        ]);
        $password = $data['password'];
        unset($data['password']);
        // The identification code becomes the panel login: another company that already signs in with it as its
        // login would make the save fail (2026-12-29).
        if (CorporateClient::query()->where('username', $data['identification_code'])->exists()) {
            return back()->withInput($request->except('password', 'password_confirmation'))
                ->withErrors(['identification_code' => __('validation.unique', ['attribute' => __('admin.identification_code')])]);
        }

        $client = CorporateInvites::register($invite, $data, $password);
        if (! $client) {
            return response()->view('partner.register-invalid', [], 410);
        }

        $request->session()->regenerate();
        $request->session()->put('corporate_client_id', $client->id);
        $request->session()->put('corporate_session_version', (int) $client->session_version);

        return redirect()->route('partner.home')->with('message', __('admin.corporate_register_done'));
    }
}
