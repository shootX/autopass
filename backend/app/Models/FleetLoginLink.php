<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class FleetLoginLink extends Model
{
    protected $guarded = ['*'];

    protected $casts = [
        'expires_at' => 'datetime',
        'used_at' => 'datetime',
    ];

    public function car(): BelongsTo
    {
        return $this->belongsTo(FleetCar::class, 'fleet_car_id');
    }
}
