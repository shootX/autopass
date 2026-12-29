<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Mail\SiteLeadMail;
use App\Models\SiteLead;
use App\Models\User;
use App\Support\SitePages;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Validator;

/** Public endpoints of the marketing site (lending/): its content and the business request form. */
class SiteController extends Controller
{
    public function page(string $page): JsonResponse
    {
        if (! in_array($page, SitePages::PAGES, true)) {
            return response()->json(['success' => false, 'error' => 'Not found'], 404);
        }

        return response()->json(SitePages::payload($page))->header('Cache-Control', 'public, max-age=60');
    }

    public function lead(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'company' => 'required|string|max:120',
            'phone' => ['required', 'string', 'max:32', 'regex:/^[0-9+()\s-]{6,32}$/'],
            'lang' => 'nullable|in:ka,en,ru',
        ]);
        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => $validator->errors()->first()], 422);
        }

        $lead = SiteLead::create($validator->validated() + ['ip' => $request->ip()]);
        self::notify($lead);

        return response()->json(['success' => true]);
    }

    /**
     * A request used to wait in Admin > Website > Requests until someone looked (2026-12-29): now it is e-mailed to
     * LEADS_NOTIFY_EMAIL (comma-separated), or to the admins' e-mails when that is empty. A mail failure never
     * loses the request: it is saved first.
     */
    public static function notify(SiteLead $lead): void
    {
        $to = array_values(array_filter(array_map('trim', explode(',', (string) config('services.leads.email')))));
        if ($to === []) {
            $to = User::query()->where('role', User::ROLE_ADMIN)->whereNotNull('email')->where('email', '!=', '')
                ->whereNull('deletion_requested_at')->where('ban', false)->pluck('email')->all();
        }
        $to = array_values(array_filter($to, fn ($email) => filter_var($email, FILTER_VALIDATE_EMAIL)));
        if ($to === []) {
            return;
        }
        try {
            // The admin answers on its own host (admin.autopass.ge); APP_URL is the public site.
            $admin = rtrim((string) (config('services.leads.admin_url') ?: config('app.url')), '/');
            Mail::to($to)->queue(new SiteLeadMail($lead, $admin.route('admin.site.leads', [], false)));
        } catch (\Throwable $e) {
            Log::warning('site_lead_mail_failed', ['lead' => $lead->id, 'exception' => $e::class]);
        }
    }
}
