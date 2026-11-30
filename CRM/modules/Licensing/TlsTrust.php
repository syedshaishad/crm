<?php

namespace Modules\Licensing;

use Composer\CaBundle\CaBundle;

/**
 * CA bundle used for every outbound HTTPS call (licence API and package
 * downloads).
 *
 * A bare PHP/cURL build — most shared hosts, and every stock Windows PHP —
 * has no usable system trust store, so TLS calls fail with "cURL error 60:
 * unable to get local issuer certificate" even though the remote certificate
 * is valid. `composer/ca-bundle` ships with the application for exactly this
 * reason; we hand cURL its Mozilla store so verification behaves the same on
 * every host.
 *
 * Verification is never optional: the weakest value this class can return is
 * `true` (use the system store), never `false`.
 */
final class TlsTrust
{
    /** Guzzle/HttpClient "verify" option: a bundle path, or true for the system store. */
    public static function verify(): string|bool
    {
        return self::bundlePath() ?? true;
    }

    /** Absolute path to a usable CA bundle file, or null when none is found. */
    public static function bundlePath(): ?string
    {
        foreach (self::candidates() as $path) {
            if (self::isUsable($path)) {
                return $path;
            }
        }

        return null;
    }

    /**
     * Where to look for a CA bundle, most specific first.
     *
     * A host that configured `curl.cainfo` or `SSL_CERT_FILE` wins, so
     * corporate mirror/proxy roots keep working. Otherwise the system store
     * is used, and the bundled Mozilla store is the guaranteed fallback.
     *
     * @return list<string>
     */
    public static function candidates(): array
    {
        $paths = [];

        // Someone deliberately pinned a bundle for cURL.
        $paths[] = (string) ini_get('curl.cainfo');

        if (class_exists(CaBundle::class)) {
            try {
                // Honours SSL_CERT_FILE / openssl.cafile / OS stores, and
                // already falls back to the bundled file when none is valid.
                $paths[] = CaBundle::getSystemCaRootBundlePath();
            } catch (\Throwable) {
                // Fall through to the remaining candidates.
            }

            try {
                $paths[] = CaBundle::getBundledCaBundlePath();
            } catch (\Throwable) {
                // Fall through to the remaining candidates.
            }
        }

        $paths[] = (string) ini_get('openssl.cafile');
        // Same file as above, but reachable even when the autoloader or the
        // vendor copy is otherwise unavailable.
        $paths[] = base_path('vendor/composer/ca-bundle/res/cacert.pem');

        $unique = [];
        foreach ($paths as $path) {
            $path = trim($path);
            if ($path !== '' && ! in_array($path, $unique, true)) {
                $unique[] = $path;
            }
        }

        return $unique;
    }

    /** True when $path is a readable, non-empty CA bundle file. */
    public static function isUsable(?string $path): bool
    {
        if (! is_string($path) || $path === '' || ! @is_file($path) || ! @is_readable($path)) {
            return false;
        }

        return (int) @filesize($path) > 0;
    }
}
