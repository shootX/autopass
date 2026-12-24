@extends('admin.layout.app')

@section('content')
    <div class="container-fluid px-4">
        @if(session()->has('message'))
            <div class="alert alert-success mt-4">{{ session()->get('message') }}</div>
        @endif
        @if(session()->has('error'))
            <div class="alert alert-danger mt-4">{{ session()->get('error') }}</div>
        @endif

        <div class="card mt-4 mb-4">
            <div class="card-header" style="display:flex;justify-content:space-between;align-items:center;gap:12px;">
                <div>{{ __('admin.corporate_invite_title') }}</div>
                <a href="{{ route('admin.corporate') }}" class="btn btn-outline-secondary">{{ __('admin.back') }}</a>
            </div>
            <div class="card-body">
                <p class="text-muted mb-0">{{ __('admin.corporate_invite_hint', ['days' => $days]) }}</p>
                <form action="{{ route('admin.corporate.invites.store') }}" method="post" class="row g-2 align-items-end">
                    @csrf
                    <div class="col-md-4"><x-form-input required type="email" title="{{ __('admin.email') }}" name="email"/></div>
                    <div class="col-md-4"><x-form-input type="text" title="{{ __('admin.corporate_invite_company') }}" name="company_name"/></div>
                    <div class="col-md-auto"><button type="submit" class="btn btn-primary"><i class="fas fa-paper-plane"></i> {{ __('admin.corporate_invite_send') }}</button></div>
                </form>
            </div>
        </div>

        <div class="card mb-4">
            <div class="card-header">{{ __('admin.corporate_invite_list') }}</div>
            <div class="card-body">
                <div class="table-responsive">
                    <table class="table table-hover">
                        <thead>
                        <tr>
                            <th>{{ __('admin.email') }}</th>
                            <th>{{ __('admin.corporate_invite_company') }}</th>
                            <th>{{ __('admin.corporate_invite_sent_at') }}</th>
                            <th>{{ __('admin.corporate_invite_expires') }}</th>
                            <th>{{ __('admin.status') }}</th>
                            <th>{{ __('admin.actions') }}</th>
                        </tr>
                        </thead>
                        <tbody>
                        @forelse($invites as $invite)
                            @php($status = $invite->status())
                            <tr>
                                <td>{{ $invite->email }}</td>
                                <td>
                                    @if($invite->client)
                                        <a href="{{ route('admin.corporate.show', $invite->client) }}">{{ $invite->client->name }}</a>
                                    @else
                                        {{ $invite->company_name ?? '—' }}
                                    @endif
                                </td>
                                <td>{{ optional($invite->sent_at)->format('d.m.Y H:i') }}</td>
                                <td>{{ $invite->expires_at->format('d.m.Y H:i') }}</td>
                                <td>
                                    <span class="badge {{ ['open' => 'bg-info text-dark', 'used' => 'bg-success', 'expired' => 'bg-secondary', 'cancelled' => 'bg-dark'][$status] }}">{{ __('admin.corporate_invite_status_'.$status) }}</span>
                                </td>
                                <td>
                                    @if($status !== 'used')
                                        <div class="btn-group">
                                            <form method="POST" action="{{ route('admin.corporate.invites.resend', $invite) }}" class="d-inline">@csrf<button type="submit" class="btn btn-sm btn-outline-primary">{{ __('admin.corporate_invite_resend') }}</button></form>
                                            @if($status === 'open')
                                                <form method="POST" action="{{ route('admin.corporate.invites.cancel', $invite) }}" class="d-inline" onsubmit="return confirm(@json(__('admin.corporate_invite_cancel_confirm')))">@csrf<button type="submit" class="btn btn-sm btn-outline-danger">{{ __('admin.corporate_invite_cancel') }}</button></form>
                                            @endif
                                        </div>
                                    @endif
                                </td>
                            </tr>
                        @empty
                            <tr><td colspan="6" class="umami-empty">{{ __('admin.corporate_invite_empty') }}</td></tr>
                        @endforelse
                        </tbody>
                    </table>
                </div>
                {{ $invites->links('pagination::bootstrap-5') }}
            </div>
        </div>
    </div>
@endsection
