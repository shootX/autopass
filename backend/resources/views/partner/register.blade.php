@extends('layouts.app')

@section('content')
@include('partner.register-brand')
<div class="umami-login ap-brand" style="width:min(720px,100%);">
    <div class="umami-login-card">
        <div class="umami-login-head">
            <img src="{{ \App\Support\PanelAsset::url('brand/logo.svg') }}" alt="autopass" style="height:32px;width:auto">
            <div>
                <div class="umami-login-title">{{ __('admin.corporate_register_title') }}</div>
                <div class="umami-login-sub">{{ __('admin.corporate_register_sub') }}</div>
            </div>
        </div>

        @if($errors->any())
            <div class="alert alert-danger">{{ __('admin.corporate_register_fix') }}</div>
        @endif

        <form method="POST" action="{{ route('partner.register.submit', ['token' => $token]) }}">
            @csrf
            <div class="form-group mt-3">
                <label for="email_field_id">{{ __('admin.email') }}</label>
                <input id="email_field_id" type="email" class="form-control" value="{{ $invite->email }}" disabled>
                <small>{{ __('admin.corporate_register_email_hint') }}</small>
            </div>
            <div class="row">
                <div class="col-md-6"><x-form-input required type="text" title="{{ __('admin.company') }}" name="name" :value="$invite->company_name"/></div>
                <div class="col-md-6"><x-form-input required type="text" title="{{ __('admin.legal_form') }}" name="legal_form" small="{{ __('admin.legal_form_hint') }}"/></div>
                <div class="col-md-6"><x-form-input required type="text" title="{{ __('admin.identification_code') }}" name="identification_code" small="{{ __('admin.corporate_register_login_hint') }}"/></div>
                <div class="col-md-6">
                    <div class="form-group mt-3">
                        <label for="vat_payer_field">{{ __('admin.vat_payer') }}<span class="text-danger">*</span></label>
                        <select class="form-control @error('vat_payer') is-invalid @enderror" id="vat_payer_field" name="vat_payer" required>
                            <option value="" disabled @selected(old('vat_payer') === null)>{{ __('admin.vat_payer') }}</option>
                            <option value="1" @selected(old('vat_payer') === '1')>{{ __('admin.vat_yes') }}</option>
                            <option value="0" @selected(old('vat_payer') === '0')>{{ __('admin.vat_no') }}</option>
                        </select>
                        @error('vat_payer')<small style="color:red;">{{ $message }}</small>@enderror
                    </div>
                </div>
                <div class="col-md-6"><x-form-input required type="text" title="{{ __('admin.legal_address') }}" name="legal_address"/></div>
                <div class="col-md-6"><x-form-input required type="text" title="{{ __('admin.actual_address') }}" name="actual_address"/></div>
                <div class="col-md-4"><x-form-input required type="text" title="{{ __('admin.bank_name') }}" name="bank_name"/></div>
                <div class="col-md-4"><x-form-input required type="text" title="{{ __('admin.bank_code') }}" name="bank_code"/></div>
                <div class="col-md-4"><x-form-input required type="text" title="{{ __('admin.bank_account') }}" name="bank_account"/></div>
                <div class="col-md-6"><x-form-input required type="text" title="{{ __('admin.contact') }}" name="contact"/></div>
                <div class="col-md-6"><x-form-input required type="text" title="{{ __('admin.phone') }}" name="phone"/></div>
                <div class="col-12"><x-form-input type="url" title="{{ __('admin.website') }}" name="website" placeholder="https://"/></div>
                <div class="col-md-6"><x-form-input required type="password" title="{{ __('admin.password') }}" name="password" small="{{ __('admin.corporate_register_password_hint') }}"/></div>
                <div class="col-md-6"><x-form-input required type="password" title="{{ __('admin.password_confirm') }}" name="password_confirmation"/></div>
            </div>
            <button type="submit" class="btn btn-primary w-100 mt-4">{{ __('admin.corporate_register_submit') }}</button>
        </form>
    </div>
</div>
@endsection
