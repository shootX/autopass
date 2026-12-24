<?php

namespace App\Http\Controllers;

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
