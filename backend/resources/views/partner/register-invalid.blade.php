@extends('layouts.app')

@section('content')
@include('partner.register-brand')
<div class="umami-login ap-brand">
    <div class="umami-login-card">
        <div class="umami-login-head">
            <img src="{{ \App\Support\PanelAsset::url('brand/logo.svg') }}" alt="autopass" style="height:32px;width:auto">
            <div class="umami-login-title">{{ __('admin.corporate_register_invalid_title') }}</div>
        </div>
        <p>{{ __('admin.corporate_register_invalid') }}</p>
        <a href="{{ route('partner.login') }}" class="btn btn-outline-primary w-100">{{ __('admin.corporate_register_to_login') }}</a>
    </div>
</div>
@endsection
