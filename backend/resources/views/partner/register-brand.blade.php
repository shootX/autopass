{{-- Autopass brand as on autopass.ge and the app (navy / mint, lending/styles.css) for the invite pages a company sees first. --}}
<style>
    body.umami-auth:has(.ap-brand) { background: #F1F4F7; }
    .ap-brand {
        --primary: #133A6B;
        --primary-hover: #0B2545;
        --text-primary: #0B1626;
        --text-muted: #45505F;
        --border-default: #D3DBE4;
        --border-muted: #E6EBF0;
        --surface-base: #FFFFFF;
        --sage: #DCEBE4;
        color: #0B1626;
    }
    .ap-brand .umami-login-card { border-color: #E6EBF0; border-top: 4px solid #9CCBB8; border-radius: 28px; padding: 32px; box-shadow: 0 12px 32px rgba(11, 37, 69, .08); }
    .ap-brand .umami-login-title { color: #133A6B; }
    .ap-brand label { color: #0B1626; font-weight: 500; }
    .ap-brand small { color: #45505F; }
    .ap-brand .form-control::placeholder { color: #9AA6B4; }
    .ap-brand .form-control:disabled { background: #DCEBE4; color: #133A6B; border-color: #DCEBE4; }
    body.umami-auth .ap-brand .btn-primary,
    body.umami-auth .ap-brand .btn-primary:focus { min-height: 52px; border-radius: 999px; background: #133A6B; border-color: #133A6B; color: #FFFFFF; font-weight: 700; }
    body.umami-auth .ap-brand .btn-primary:hover,
    body.umami-auth .ap-brand .btn-primary:active { background: #0B2545; border-color: #0B2545; }
    body.umami-auth .ap-brand .btn-outline-primary { min-height: 52px; border-radius: 999px; color: #133A6B; border-color: #133A6B; font-weight: 700; }
    body.umami-auth .ap-brand .btn-outline-primary:hover { background: #133A6B; color: #FFFFFF; }
    .ap-brand .alert-danger { background: #FBECE9; border-color: #F3D2CB; color: #8A2A1B; }
</style>
