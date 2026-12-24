<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\CorporateClient;
use App\Models\CorporateInvite;
use App\Services\CorporateInvites;
use App\Support\AdminAudit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Throwable;

class CorporateInvitesController extends Controller
{
    public function index()
    {
        $invites = CorporateInvite::query()->with('client:id,name')->orderByDesc('id')->paginate(20);

        return view('admin.corporate.invites', ['invites' => $invites, 'days' => CorporateInvites::days()]);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'email' => ['required', 'email', 'max:160'],
            'company_name' => ['nullable', 'string', 'max:200'],
        ]);
        $email = Str::lower(trim($data['email']));
        if (CorporateClient::query()->whereRaw('lower(email) = ?', [$email])->exists()) {
            return back()->withInput()->withErrors(['email' => __('admin.corporate_invite_email_taken')]);
        }

        try {
            $invite = CorporateInvites::send($email, $data['company_name'] ?? null, (int) auth()->id());
        } catch (Throwable $e) {
            Log::warning('corporate_invite_mail_failed', ['exception' => $e::class]);

            return back()->withInput()->withErrors(['email' => __('admin.corporate_invite_mail_failed')]);
        }
        AdminAudit::record('corporate_invite', (int) $invite->id, 'create', 'email', null, $email);

        return redirect()->route('admin.corporate.invites')->with('message', __('admin.corporate_invite_sent', ['email' => $email]));
    }

    public function resend(CorporateInvite $invite)
    {
        if ($invite->used_at !== null) {
            return back()->with('error', __('admin.corporate_invite_already_used'));
        }
        if (CorporateClient::query()->whereRaw('lower(email) = ?', [$invite->email])->exists()) {
            return back()->with('error', __('admin.corporate_invite_email_taken'));
        }

        try {
            CorporateInvites::resend($invite);
        } catch (Throwable $e) {
            Log::warning('corporate_invite_mail_failed', ['exception' => $e::class]);

            return back()->with('error', __('admin.corporate_invite_mail_failed'));
        }
        AdminAudit::record('corporate_invite', (int) $invite->id, 'resend');

        return back()->with('message', __('admin.corporate_invite_sent', ['email' => $invite->email]));
    }

    public function cancel(CorporateInvite $invite)
    {
        if ($invite->used_at === null) {
            CorporateInvites::cancel($invite);
            AdminAudit::record('corporate_invite', (int) $invite->id, 'cancel');
        }

        return back()->with('message', __('admin.corporate_invite_cancelled'));
    }
}
