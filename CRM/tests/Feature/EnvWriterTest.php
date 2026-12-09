<?php

namespace Tests\Feature;

use Modules\Installer\EnvWriter;
use Tests\TestCase;

class EnvWriterTest extends TestCase
{
    private string $dir;

    protected function setUp(): void
    {
        parent::setUp();
        $this->dir = sys_get_temp_dir().'/envwriter-'.uniqid();
        mkdir($this->dir);
        file_put_contents($this->dir.'/.env', "APP_NAME=Test\nAPP_KEY=base64:old\n");
    }

    protected function tearDown(): void
    {
        foreach (glob($this->dir.'/{,.}*', GLOB_BRACE) ?: [] as $f) {
            if (is_file($f)) {
                unlink($f);
            }
        }
        @rmdir($this->dir);
        parent::tearDown();
    }

    public function test_it_updates_existing_keys_and_appends_new_ones(): void
    {
        (new EnvWriter($this->dir))->write(['APP_KEY' => 'base64:new', 'APP_INSTALLED' => 'true']);

        $env = file_get_contents($this->dir.'/.env');
        $this->assertStringContainsString('APP_KEY=base64:new', $env);
        $this->assertStringContainsString('APP_NAME=Test', $env);
        $this->assertStringContainsString('APP_INSTALLED=true', $env);
    }

    public function test_it_keeps_only_the_newest_backup(): void
    {
        file_put_contents($this->dir.'/.env.backup.20200101000000', "OLD=1\n");
        file_put_contents($this->dir.'/.env.backup.20210101000000', "OLD=2\n");

        (new EnvWriter($this->dir))->write(['APP_KEY' => 'base64:new']);

        $backups = glob($this->dir.'/.env.backup.*') ?: [];
        $this->assertCount(1, $backups);
        $this->assertStringContainsString('APP_KEY=base64:old', file_get_contents($backups[0]));
    }
}
