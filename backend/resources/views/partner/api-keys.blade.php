@extends('partner.layout')

@section('content')
    <div class="container-fluid px-4">
        @if(session()->has('message'))
            <div class="alert alert-success mt-4">{{ session()->get('message') }}</div>
        @endif
        <div class="card mt-4 mb-4" style="max-width:760px">
            <div class="card-header">{{ __('admin.api_keys') }}</div>
            <div class="card-body">
                @if($open)
                    <label class="fw-bold" for="live_key">{{ __('admin.api_live_key') }}</label>
                    @if($liveKey)
                        <div class="input-group mt-1">
                            <input class="form-control font-monospace" id="live_key" readonly value="{{ $liveKey }}">
                            <button class="btn btn-outline-secondary copy-key" type="button" data-target="live_key">{{ __('admin.api_key_copy') }}</button>
                        </div>
                    @else
                        <div class="alert alert-warning mt-1 mb-0" id="live_key">{{ __('admin.api_key_old', ['last4' => $corporate->api_token_last4]) }}</div>
                    @endif
                    <form action="{{ route('partner.api_keys.reset') }}" method="post" class="mt-2" onsubmit="return confirm(@json(__('admin.corporate_token_confirm')))">
                        @csrf
                        <button class="btn btn-outline-danger btn-sm" type="submit">{{ __('admin.corporate_token_reset_btn') }}</button>
                    </form>

                    <label class="fw-bold mt-4" for="test_key">{{ __('admin.api_test_key') }}</label>
                    <div class="input-group mt-1">
                        <input class="form-control font-monospace" id="test_key" readonly value="{{ $testKey }}">
                        <button class="btn btn-outline-secondary copy-key" type="button" data-target="test_key">{{ __('admin.api_key_copy') }}</button>
                    </div>
                    <small class="d-block mt-1">{{ __('admin.api_test_hint') }}</small>

                    <p class="mt-4 mb-1">{{ __('admin.api_key_safe') }}</p>
                    <p class="text-muted">{{ __('admin.api_open_until', ['minutes' => $minutes]) }}</p>
                @elseif($email === null)
                    <div class="alert alert-warning">{{ __('admin.api_no_email') }}</div>
                @else
                    <p>{{ __('admin.api_code_intro', ['email' => $email]) }}</p>
                    @if($codeSent)
                        <form action="{{ route('partner.api_keys.open') }}" method="post" autocomplete="off">
                            @csrf
                            <label for="code">{{ __('admin.api_code_label') }}</label>
                            <input class="form-control mt-1" style="max-width:220px" id="code" name="code" inputmode="numeric" autocomplete="one-time-code" maxlength="7" required autofocus>
                            <button class="btn btn-primary mt-3" type="submit">{{ __('admin.api_code_open') }}</button>
                        </form>
                    @endif
                    <form action="{{ route('partner.api_keys.code') }}" method="post" class="mt-3">
                        @csrf
                        <button class="btn {{ $codeSent ? 'btn-outline-secondary btn-sm' : 'btn-primary' }}" type="submit">{{ $codeSent ? __('admin.api_code_again') : __('admin.api_code_send') }}</button>
                    </form>
                @endif
                @error('code')<div class="alert alert-danger mt-3 mb-0">{{ $message }}</div>@enderror
                <hr>
                <a href="{{ \App\Http\Controllers\PartnerApiKeysController::docsUrl() }}" target="_blank" rel="noopener">{{ __('admin.api_docs') }}</a>
            </div>
        </div>
    </div>
@endsection

@push('js')
    <script>
        $('.copy-key').on('click', function () {
            const button = $(this);
            const input = document.getElementById(button.data('target'));
            input.select();
            const done = () => button.text(@json(__('admin.api_key_copied')));
            // The clipboard API needs https; the older command works on plain http too.
            if (navigator.clipboard) navigator.clipboard.writeText(input.value).then(done);
            else if (document.execCommand('copy')) done();
        });
        @if($open)
        // The keys leave the screen when their time is over.
        setTimeout(() => location.reload(), {{ $minutes * 60 * 1000 + 1000 }});
        @endif
    </script>
@endpush
