<?php

// Sign-in answers in the language the app names (2026-12-25: the English app showed Georgian server texts).
it('answers a wrong phone number in the app language', function (string $lang, string $text) {
    $this->withHeader('X-App-Lang', $lang)->postJson('/api/auth/code', ['phone' => '123'])
        ->assertStatus(422)->assertJsonPath('error', $text);
})->with([
    ['ka', 'ნომრის ფორმატი არასწორია.'],
    ['en', 'The phone number format is wrong.'],
    ['ru', 'Неверный формат номера телефона.'],
]);

it('answers a wrong sign-in code in the app language', function () {
    $this->withHeader('X-App-Lang', 'en')->postJson('/api/auth/verify', ['temp_code' => 'nope', 'code' => '000000'])
        ->assertStatus(422)->assertJsonPath('error', 'The code is wrong or has expired.');
});

it('keeps every fixed text in all three languages', function () {
    foreach (require lang_path('api_messages.php') as $key => $texts) {
        foreach (['ka', 'en', 'ru'] as $lang) {
            expect($texts[$lang] ?? '')->not->toBe('', "$key has no $lang text");
        }
    }
});
