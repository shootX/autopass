{{--
    Shared Autopass e-mail frame (live brand: navy #133A6B / navy-deep #0B2545 /
    mint #9CCBB8 / sage #DCEBE4, FiraGO). Every mail view extends this one so they
    all look like the corporate invite.

    Sections: title, preheader, eyebrow (optional), heading, subheading (optional), content.
    Inside content use the brand colours: text #45505F, strong #133A6B, muted #9AA6B4.
--}}
<!DOCTYPE html>
<html lang="ka">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta http-equiv="X-UA-Compatible" content="IE=edge">
    <meta name="color-scheme" content="light">
    <title>@yield('title', 'Autopass')</title>
    <style>
        body { margin:0; padding:0; background-color:#F1F4F7; font-family:FiraGO, Arial, Helvetica, sans-serif; color:#133A6B; }
        table { border-spacing:0; border-collapse:collapse; }
        a { color:#133A6B; }
        @media only screen and (max-width:600px) {
            .container { width:100% !important; }
            .content { padding:30px 20px !important; }
            .hero { padding:30px 20px !important; }
            .hero-title { font-size:24px !important; line-height:32px !important; }
            .code { font-size:34px !important; letter-spacing:8px !important; }
        }
    </style>
</head>
<body>
{{-- Preheader: the line mail apps show next to the subject. --}}
<div style="display:none;max-height:0;overflow:hidden;opacity:0;color:#F1F4F7;">
    @yield('preheader')
</div>

<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#F1F4F7;padding:40px 10px;">
    <tr>
        <td align="center">
            <table class="container" width="600" cellpadding="0" cellspacing="0" border="0" style="width:600px;max-width:600px;background-color:#ffffff;border-radius:12px;overflow:hidden;">

                <!-- Logo -->
                <tr>
                    <td align="center" style="padding:32px 20px 28px 20px;">
                        @isset($message)
                            <img src="{{ $message->embed(public_path('brand/logo-email.png')) }}" width="184" height="44" alt="autopass" style="display:block;border:0;width:184px;height:44px;">
                        @else
                            <img src="{{ rtrim((string) config('app.url'), '/') }}/brand/logo-email.png" width="184" height="44" alt="autopass" style="display:block;border:0;width:184px;height:44px;">
                        @endisset
                    </td>
                </tr>

                <!-- Hero -->
                <tr>
                    <td class="hero" style="background-color:#133A6B;padding:40px 50px;border-bottom:4px solid #9CCBB8;">
                        <div style="font-size:12px;line-height:18px;letter-spacing:2px;text-transform:uppercase;color:#9CCBB8;font-weight:700;">
                            @yield('eyebrow', 'Autopass')
                        </div>
                        <div class="hero-title" style="margin-top:10px;font-size:28px;line-height:36px;font-weight:700;color:#ffffff;">
                            @yield('heading')
                        </div>
                        @hasSection('subheading')
                            <div style="margin-top:12px;font-size:15px;line-height:24px;color:#C3D2E3;">
                                @yield('subheading')
                            </div>
                        @endif
                    </td>
                </tr>

                <!-- Content -->
                <tr>
                    <td class="content" style="padding:36px 50px 40px 50px;">
                        @yield('content')
                    </td>
                </tr>

                <!-- Footer -->
                <tr>
                    <td align="center" style="background-color:#0B2545;border-top:4px solid #9CCBB8;padding:26px 30px;">
                        <div style="font-size:12px;line-height:18px;color:#C3D2E3;">
                            © {{ date('Y') }} Autopass · <a href="https://autopass.ge" style="color:#9CCBB8;text-decoration:none;">autopass.ge</a>
                        </div>
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>
