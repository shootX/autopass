@props(['value' => null])
@php($forms = \App\Support\CorporateClientRules::legalForms($value))
@php($selected = (string) old('legal_form', $value))
<div class="form-group mt-3">
    <label for="legal_form_field_id">{{ __('admin.legal_form') }}<span class="text-danger">*</span></label>
    <select required name="legal_form" id="legal_form_field_id" class="form-control @error('legal_form') is-invalid @enderror">
        <option value="" disabled @selected($selected === '')>{{ __('admin.legal_form_pick') }}</option>
        @foreach($forms as $short => $full)
            <option value="{{ $short }}" @selected($selected === $short)>{{ $short === $full ? $short : $short.' · '.$full }}</option>
        @endforeach
    </select>
    @error('legal_form')<small style="color:red;">{{ $message }}</small>@enderror
</div>
