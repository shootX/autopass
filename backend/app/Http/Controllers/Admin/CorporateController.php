<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Mail\TemporaryPasswordMail;
use App\Models\CorporateClient;
use App\Models\CorporateInvoice;
use App\Models\CorporateWash;
use App\Models\FleetCar;
use App\Services\CorporateWashes;
use App\Services\FleetCars;
use App\Services\Security\TemporaryPassword;
use App\Support\AdminAudit;
use App\Support\CorporateWashPanel;
use App\Support\SessionRevoker;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Validation\Rule;
use PhpOffice\PhpSpreadsheet\IOFactory;
use Throwable;

class CorporateController extends Controller
{
    public function index(Request $request)
    {
        $q = trim((string) $request->query('q', ''));
        $clients = CorporateClient::query()
            ->withCount('cars')
            ->when($q !== '', function ($query) use ($q) {
                $query->where(function ($inner) use ($q) {
                    $inner->where('name', 'ilike', '%'.$q.'%')
                        ->orWhere('phone', 'ilike', '%'.$q.'%')
                        ->orWhere('identification_code', 'ilike', '%'.$q.'%')
                        ->orWhere('contact', 'ilike', '%'.$q.'%');
                });
            })
            ->orderByDesc('id')
            ->paginate(15)
            ->withQueryString();

        $openInvoices = CorporateInvoice::query()->where('status', CorporateInvoice::STATUS_ISSUED)->count();

        return view('admin.corporate.index', compact('clients', 'q', 'openInvoices'));
    }

    public function addPage()
    {
        return view('admin.corporate.form', ['client' => null]);
    }

    public function store(Request $request)
    {
        $data = $this->validateClient($request);
        if (CorporateClient::query()->where('username', $data['identification_code'])->exists()) {
            return back()->withInput()->withErrors(['identification_code' => __('admin.identification_taken')]);
        }

        $plain = TemporaryPassword::generate();
        $hours = (int) config('security.temp_password_hours');

        try {
            $client = DB::transaction(function () use ($data, $plain, $hours) {
                $data['username'] = $data['identification_code'];
                $data['password'] = $plain;
                $data['credentials_custom'] = false;
                $data['password_must_change'] = true;
                $data['temp_password_expires_at'] = now()->addHours($hours);
                $data['session_version'] = 1;
                $data['api_token'] = CorporateClient::makeToken();
                $client = CorporateClient::query()->forceCreate($data);

                Mail::to($client->email)->send(new TemporaryPasswordMail(
                    $client->name,
                    (string) $client->username,
                    $plain,
                    $hours
                ));

                return $client;
            });
        } catch (Throwable $e) {
            Log::warning('corporate_temp_password_failed', ['exception' => $e::class]);

            return back()->withInput()->withErrors(['email' => __('admin.temp_password_email_failed')]);
        }

        return redirect()->route('admin.corporate.show', $client)->with('message', __('admin.temp_password_sent'))->with('corporate_api_token', $client->api_token);
    }

    public function editPage(CorporateClient $corporate)
    {
        return view('admin.corporate.form', ['client' => $corporate]);
    }

    public function save(Request $request, CorporateClient $corporate)
    {
        $corporate->fill($this->validateClient($request, $corporate));
        if (! $corporate->credentials_custom && $corporate->isDirty('identification_code')) {
            $taken = CorporateClient::query()
                ->where('username', $corporate->identification_code)
                ->where('id', '!=', $corporate->id)
                ->exists();
            if ($taken) {
                return back()->withInput()->withErrors(['identification_code' => __('admin.identification_taken')]);
            }
            $corporate->username = $corporate->identification_code;
        }
        $corporate->save();

        return redirect()->route('admin.corporate.show', $corporate)->with('message', __('admin.corporate_updated'));
    }

    public function ban(CorporateClient $corporate)
    {
        $corporate->forceFill(['ban' => ! $corporate->ban])->save();
        // Panel sessions die via session_version; the API key is refused while banned.
        SessionRevoker::corporate($corporate);
        AdminAudit::record('corporate', (int) $corporate->id, $corporate->ban ? 'ban' : 'unban');

        return redirect()->back()->with('message', __('admin.client_ban_status', [
            'status' => $corporate->ban ? __('admin.banned') : __('admin.unbanned'),
        ]));
    }

    public function delete(CorporateClient $corporate)
    {
        // Washes, ledger and invoices would go with the company; a company with history is blocked instead.
        if ($corporate->invoices()->exists() || $corporate->washMoves()->exists()
            || CorporateWash::query()->where('corporate_client_id', $corporate->id)->exists()) {
            return redirect()->route('admin.corporate')->with('error', __('admin.corporate_has_history'));
        }
        $corporate->delete();

        return redirect()->route('admin.corporate')->with('message', __('admin.corporate_deleted'));
    }

    public function show(CorporateClient $corporate)
    {
        $cars = $corporate->cars()->with('userCar.model')->orderByDesc('id')->paginate(20);

        $invoices = $corporate->invoices()->orderByDesc('id')->paginate(10, ['*'], 'invoices')->fragment('invoices');

        return view('admin.corporate.show', compact('corporate', 'cars', 'invoices') + CorporateWashPanel::data($corporate, true));
    }

    public function storeCar(Request $request, CorporateClient $corporate)
    {
        $data = $this->carFields($request);
        if ($data instanceof RedirectResponse) {
            return $data;
        }

        $result = FleetCars::add($corporate, $data, 'manual', $body);
        if ($result !== 'added') {
            return redirect()->back()->withInput()->withErrors(FleetCars::addError($result));
        }

        return redirect()->route('admin.corporate.show', $corporate)->with('message', FleetCars::addedMessage($body));
    }

    public function deleteCar(CorporateClient $corporate, FleetCar $car)
    {
        abort_unless($car->corporate_client_id === $corporate->id, 404);
        CorporateWashes::deleteCar($car, 'admin', (int) auth()->id());

        return redirect()->route('admin.corporate.show', $corporate)->with('message', __('admin.fleet_car_deleted'));
    }

    public function import(Request $request, CorporateClient $corporate)
    {
        $request->validate([
            'file' => ['required', 'file', 'mimes:xlsx,xls,csv,txt', 'max:5120'],
        ]);

        $sheet = IOFactory::load($request->file('file')->getRealPath())->getActiveSheet()->toArray();
        $result = FleetCars::importSheet($corporate, $sheet, 'excel');

        return redirect()->route('admin.corporate.show', $corporate)
            ->with('message', __('admin.fleet_imported', ['added' => $result['added'], 'skipped' => $result['skipped']])
                .($result['pending'] > 0 ? ' '.__('admin.fleet_imported_pending', ['count' => $result['pending']]) : ''))
            ->with('fleet_import_errors', array_slice($result['errors'], 0, 50));
    }

    public function template()
    {
        $csv = FleetCars::templateCsv();

        return response($csv, 200, [
            'Content-Type' => 'text/csv; charset=UTF-8',
            'Content-Disposition' => 'attachment; filename="fleet-template.csv"',
        ]);
    }

    public function token(CorporateClient $corporate)
    {
        $corporate->forceFill(['api_token' => CorporateClient::makeToken()])->save();

        // Shown once on the next page; only the hash stays in the database.
        return redirect()->route('admin.corporate.show', $corporate)
            ->with('message', __('admin.corporate_token_reset'))
            ->with('corporate_api_token', $corporate->api_token);
    }

    public function temporaryPassword(CorporateClient $corporate)
    {
        if (! filter_var((string) $corporate->email, FILTER_VALIDATE_EMAIL)) {
            return back()->withErrors(['email' => __('admin.temp_password_email_failed')]);
        }

        $plain = TemporaryPassword::generate();
        $hours = (int) config('security.temp_password_hours');
        $previous = $corporate->only([
            'password',
            'password_must_change',
            'temp_password_expires_at',
            'session_version',
            'credentials_retired_at',
        ]);

        try {
            DB::transaction(function () use ($corporate, $plain, $hours) {
                $corporate->password = $plain;
                $corporate->password_must_change = true;
                $corporate->temp_password_expires_at = now()->addHours($hours);
                $corporate->session_version = (int) $corporate->session_version + 1;
                $corporate->credentials_retired_at = null;
                $corporate->save();

                Mail::to($corporate->email)->send(new TemporaryPasswordMail(
                    $corporate->name,
                    (string) $corporate->username,
                    $plain,
                    $hours
                ));
            });
        } catch (Throwable $e) {
            $corporate->forceFill($previous)->save();
            Log::warning('corporate_temp_password_failed', ['exception' => $e::class]);

            return back()->withErrors(['email' => __('admin.temp_password_email_failed')]);
        }

        return redirect()->route('admin.corporate.show', $corporate)->with('message', __('admin.temp_password_sent'));
    }

    /** The form's car: catalog brand and model ids, year and body type. */
    private function carFields(Request $request): array|RedirectResponse
    {
        $data = $request->validate([
            'plate' => ['required', 'string', 'max:20'],
            'phone' => ['required', 'string', 'max:32'],
            'driver_name' => ['required', 'string', 'max:64'],
            'driver_surname' => ['required', 'string', 'max:64'],
            'insurance_contract' => ['nullable', 'string', 'max:64'],
            'external_id' => ['nullable', 'string', 'max:64'],
            'brand_id' => ['required', 'integer', 'min:1'],
            'model_id' => ['required', 'integer', 'min:1'],
            'year' => ['required', 'integer'],
            'body_type' => ['required', 'string', 'max:32'],
        ]);

        if (! FleetCars::validPlate($data['plate'])) {
            return back()->withInput()->withErrors(['plate' => __('admin.fleet_plate_format')]);
        }

        return $data;
    }

    private function validateClient(Request $request, ?CorporateClient $current = null): array
    {
        $request->merge([
            'identification_code' => preg_replace('/\D/', '', (string) $request->input('identification_code')),
        ]);

        return $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:200'],
            'legal_form' => ['required', 'string', 'max:40'],
            'identification_code' => ['required', 'regex:/^\d{9,11}$/', Rule::unique('corporate_clients', 'identification_code')->ignore($current?->id)],
            'legal_address' => ['required', 'string', 'max:255'],
            'actual_address' => ['required', 'string', 'max:255'],
            'bank_name' => ['required', 'string', 'max:120'],
            'bank_code' => ['required', 'string', 'max:20'],
            'bank_account' => ['required', 'string', 'max:40'],
            'contact' => ['required', 'string', 'max:160'],
            'phone' => ['required', 'string', 'max:32'],
            'email' => ['required', 'email', 'max:160', Rule::unique('corporate_clients', 'email')->ignore($current?->id)],
            'website' => ['nullable', 'url', 'max:200'],
            'vat_payer' => ['required', 'boolean'],
            'note' => ['nullable', 'string', 'max:2000'],
        ]);
    }
}
