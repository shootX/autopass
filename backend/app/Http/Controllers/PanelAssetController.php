<?php

namespace App\Http\Controllers;

use App\Support\PanelAsset;

class PanelAssetController extends Controller
{
    private const TYPES = [
        'css' => 'text/css; charset=utf-8',
        'js' => 'text/javascript; charset=utf-8',
        'svg' => 'image/svg+xml',
        'png' => 'image/png',
        'jpg' => 'image/jpeg',
        'jpeg' => 'image/jpeg',
        'webp' => 'image/webp',
        'ico' => 'image/x-icon',
        'woff' => 'font/woff',
        'woff2' => 'font/woff2',
        'ttf' => 'font/ttf',
        'map' => 'application/json',
    ];

    public function show(string $path)
    {
        $folder = strtok($path, '/');
        $type = self::TYPES[strtolower(pathinfo($path, PATHINFO_EXTENSION))] ?? null;
        abort_if(! in_array($folder, PanelAsset::FOLDERS, true) || $type === null || str_contains($path, '..'), 404);

        $file = realpath(public_path($path));
        $root = realpath(public_path($folder));
        abort_if($file === false || $root === false || ! str_starts_with($file, $root.DIRECTORY_SEPARATOR) || ! is_file($file), 404);

        // Vite files carry a content hash in the name; the rest may change with a deploy.
        $cache = $folder === 'build' ? 'public, max-age=31536000, immutable' : 'public, max-age=3600';

        return response()->file($file, ['Content-Type' => $type, 'Cache-Control' => $cache, 'X-Content-Type-Options' => 'nosniff']);
    }
}
