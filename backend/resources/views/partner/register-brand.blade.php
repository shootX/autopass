{{-- Autopass brand palette (docs/DESIGN.md: forest / lime) for the invite pages a company sees first. --}}
<style>
    body.umami-auth:has(.ap-brand) { background: #F7F9F4; }
    .ap-brand {
        --primary: #14482F;
        --primary-hover: #2D7F50;
        --text-primary: #0E1712;
        --text-muted: #5E6A62;
        --border-default: #DCE1DB;
        --border-muted: #EDF0EC;
        --surface-base: #FFFFFF;
        --sage: #DCEFD0;
        color: #0E1712;
    }
    .ap-brand .umami-login-card { border-color: #DCE1DB; border-top: 4px solid #B5DD3A; box-shadow: 0 12px 32px rgba(20, 72, 47, .08); }
    .ap-brand .umami-login-title { color: #14482F; }
    .ap-brand label { color: #0E1712; font-weight: 500; }
    .ap-brand small { color: #5E6A62; }
    .ap-brand .text-danger { color: #D64541 !important; }
    .ap-brand .form-control::placeholder { color: #A2ABA4; }
    .ap-brand .form-control:disabled { background: #EEF6E8; color: #14482F; border-color: #DCEFD0; }
    body.umami-auth .ap-brand .btn-primary,
    body.umami-auth .ap-brand .btn-primary:focus { background: #B5DD3A; border-color: #B5DD3A; color: #14482F; font-weight: 700; }
    body.umami-auth .ap-brand .btn-primary:hover,
    body.umami-auth .ap-brand .btn-primary:active { background: #8DB523; border-color: #8DB523; color: #0E1712; }
    body.umami-auth .ap-brand .btn-outline-primary { color: #14482F; border-color: #14482F; }
    body.umami-auth .ap-brand .btn-outline-primary:hover { background: #14482F; border-color: #14482F; color: #FFFFFF; }
    .ap-brand .alert-danger { background: #FBECEB; border-color: #F3C9C7; color: #9E2F2C; }
</style>
