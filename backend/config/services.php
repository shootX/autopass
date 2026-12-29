<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Mailgun, Postmark, AWS and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'token' => env('POSTMARK_TOKEN'),
    ],

    'resend' => [
        'key' => env('RESEND_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'carapi' => [
        'url' => env('CARAPI_URL', 'https://geoapi.ge/api/v1'),
        'secret' => env('CARAPI_SECRET'),
    ],

    'flitt' => [
        'merchant_id' => env('FLITT_PAY_NUMBER', '1549901'),
        'secret' => env('FLITT_PAYMENT_KEY'),
    ],

    'tbc' => [
        'base_url' => env('TBC_BASE_URL', 'https://test-api.tbcbank.ge'),
        'api_key' => env('TBC_API_KEY'),
        'client_id' => env('TBC_CLIENT_ID'),
        'client_secret' => env('TBC_CLIENT_SECRET'),
    ],

    // Package auto-renewal is hidden until a recurring charge exists (owner, 2026-10-28).
    'auto_renew' => (bool) env('AUTO_RENEW_ENABLED', false),

    // Apple push (token auth). Admin > Push overrides these when filled. APNS_KEY is the .p8 file's text.
    'apns' => [
        'key_id' => env('APNS_KEY_ID'),
        'team_id' => env('APNS_TEAM_ID'),
        'bundle_id' => env('APNS_BUNDLE_ID'),
        'key' => env('APNS_KEY'),
    ],

    'app_stores' => [
        'ios' => env('APP_STORE_URL_IOS'),
        'android' => env('APP_STORE_URL_ANDROID'),
    ],

    // Who gets an e-mail when a company leaves its phone on autopass.ge (comma-separated). Empty: the admins.
    'leads' => [
        'email' => env('LEADS_NOTIFY_EMAIL'),
        'admin_url' => env('ADMIN_URL', 'https://admin.autopass.ge'),
    ],

];
