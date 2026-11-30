<?php

namespace Tests\Feature;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Modules\Licensing\LicensifyClient;
use Modules\Licensing\LicensifyException;
use Modules\Licensing\TlsTrust;
use Tests\TestCase;

/**
 * Outbound HTTPS must verify certificates on every host, including bare PHP
 * builds with no system trust store (the "cURL error 60" case).
 */
class TlsTrustTest extends TestCase
{
    public function test_a_ca_bundle_ships_with_the_application(): void
    {
        $path = TlsTrust::bundlePath();

        $this->assertNotNull($path, 'No usable CA bundle was found; licence checks cannot verify TLS.');
        $this->assertFileExists($path);
        $this->assertGreaterThan(1024, filesize($path), 'A CA bundle smaller than 1 KB is not a trust store.');
        $this->assertStringContainsString(
            'BEGIN CERTIFICATE',
            (string) file_get_contents($path),
            'The bundle does not look like PEM certificates.'
        );
    }

    public function test_the_bundled_mozilla_store_is_a_candidate(): void
    {
        $this->assertContains(
            str_replace('\\', '/', base_path('vendor/composer/ca-bundle/res/cacert.pem')),
            array_map(static fn ($p) => str_replace('\\', '/', $p), TlsTrust::candidates())
        );
    }

    public function test_verification_can_never_be_disabled(): void
    {
        $verify = TlsTrust::verify();

        $this->assertNotFalse($verify, 'verify=false would silently disable TLS.');
        $this->assertNotNull($verify);

        if (is_string($verify)) {
            $this->assertFileExists($verify);
        } else {
            $this->assertTrue($verify);
        }
    }

    public function test_unusable_paths_are_rejected(): void
    {
        $empty = tempnam(sys_get_temp_dir(), 'ca-empty-');
        $this->assertNotFalse($empty);

        try {
            $this->assertFalse(TlsTrust::isUsable(null));
            $this->assertFalse(TlsTrust::isUsable(''));
            $this->assertFalse(TlsTrust::isUsable($empty), 'An empty file is not a trust store.');
            $this->assertFalse(TlsTrust::isUsable(sys_get_temp_dir()), 'A directory is not a CA file.');
            $this->assertFalse(TlsTrust::isUsable(__DIR__.'/does-not-exist.pem'));
        } finally {
            @unlink($empty);
        }
    }

    public function test_a_certificate_failure_is_reported_in_plain_language(): void
    {
        Http::fake(function () {
            throw new ConnectionException(
                'cURL error 60: SSL certificate problem: unable to get local issuer certificate'
            );
        });

        $client = new LicensifyClient('https://license.example.test', 'lk_test', 'test-secret');

        try {
            $client->ping();
            $this->fail('A TLS failure must not be swallowed.');
        } catch (LicensifyException $e) {
            $this->assertStringContainsString('TLS certificate could not be verified', $e->getMessage());
            $this->assertStringContainsString('CA bundle', $e->getMessage());
            $this->assertStringNotContainsString('cURL error 60', $e->getMessage());
        }
    }

    public function test_other_transport_failures_keep_their_detail(): void
    {
        Http::fake(function () {
            throw new ConnectionException('cURL error 28: Operation timed out after 10000 milliseconds');
        });

        $client = new LicensifyClient('https://license.example.test', 'lk_test', 'test-secret');

        try {
            $client->ping();
            $this->fail('A transport failure must not be swallowed.');
        } catch (LicensifyException $e) {
            $this->assertStringContainsString('License server unreachable', $e->getMessage());
            $this->assertStringContainsString('timed out', $e->getMessage());
        }
    }
}
