<?php

namespace App\Http\Middleware;

use App\Support\PanelAsset;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Vite;
use Symfony\Component\HttpFoundation\Response;

/** Company panel pages load their Vite build through /partner/assets (see PanelAsset). */
class PanelAssets
{
    public function handle(Request $request, Closure $next): Response
    {
        Vite::createAssetPathsUsing(fn (string $path) => PanelAsset::url($path));

        return $next($request);
    }
}
