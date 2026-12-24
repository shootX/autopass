<?php

namespace App\Support;

/**
 * The company panel's static files, served by Laravel under /partner/assets/...: on autopass.ge the web
 * server sends only /partner (not /css, /brand, /build) to Laravel, so plain /css/... links reach the site.
 */
class PanelAsset
{
    public const PREFIX = '/partner/assets/';

    /** Folders of public/ the route may serve. */
    public const FOLDERS = ['brand', 'build', 'css', 'fonts', 'images', 'js'];

    public static function url(string $path): string
    {
        return self::PREFIX.ltrim($path, '/');
    }
}
