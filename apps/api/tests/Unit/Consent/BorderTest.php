<?php

namespace Tests\Unit\Consent;

use PHPUnit\Framework\TestCase;
use RecursiveDirectoryIterator;
use RecursiveIteratorIterator;

/**
 * Dental Consent becomes a program of its own. Until then this border is frozen: what Consent may use of DentLegal, and
 * where DentLegal may name Consent. Each line here is one thing that the split has to replace, so the lists may only get
 * shorter. If this test is red, the new code belongs on the other side, or has to do without the other side.
 */
class BorderTest extends TestCase
{
    /** What Consent uses of the rest. */
    private const CONSENT_MAY_USE = [
        'App\Modules\Audit\AuditLogger',
        'App\Modules\Documents\DocumentVault',
        'App\Modules\Identity\Actions\IssueDentistToken',
        'App\Modules\Identity\Actions\PasswordLogin',
        'App\Modules\Identity\Enums\Role',
        'App\Modules\Identity\Enums\UserStatus',
        'App\Modules\Identity\Http\Controllers\PasswordAuthController',
        'App\Modules\Identity\Models\User',
        'App\Modules\Identity\Support\ActivationCode',
        'App\Support\Api\ApiException',
        'App\Support\Api\FieldErrors',
        'App\Support\Phone',
    ];

    /** The files outside Consent that name it: three that put the program together, and one real tie (the token's ability). */
    private const MAY_NAME_CONSENT = [
        'app/Modules/Identity/Actions/PasswordLogin.php',
        'app/Providers/AppServiceProvider.php',
        'bootstrap/app.php',
        'routes/api.php',
    ];

    private const CONSENT = 'App\Modules\Consent\\';

    public function test_consent_uses_only_what_is_on_the_list(): void
    {
        $used = [];
        foreach ($this->phpFiles('app/Modules/Consent') as $file) {
            foreach (self::namesIn((string) file_get_contents($this->root().'/'.$file)) as $name) {
                if (! str_starts_with($name, self::CONSENT)) {
                    $used[$name] = $file;
                }
            }
        }
        ksort($used);

        $this->assertSame([], array_diff_key($used, array_flip(self::CONSENT_MAY_USE)), 'Dental Consent uses something new of DentLegal.');
        $this->assertSame([], array_values(array_diff(self::CONSENT_MAY_USE, array_keys($used))), 'No longer used: take it off the list.');
    }

    public function test_only_the_listed_files_name_consent(): void
    {
        $naming = [];
        foreach (['app', 'bootstrap', 'config', 'routes'] as $folder) {
            foreach ($this->phpFiles($folder) as $file) {
                if (str_starts_with($file, 'app/Modules/Consent/') || str_starts_with($file, 'bootstrap/cache/')) {
                    continue;
                }
                foreach (self::namesIn((string) file_get_contents($this->root().'/'.$file)) as $name) {
                    if (str_starts_with($name, self::CONSENT)) {
                        $naming[$file] = true;
                    }
                }
            }
        }
        ksort($naming);

        $this->assertSame(self::MAY_NAME_CONSENT, array_keys($naming), 'The files outside Dental Consent that name it have changed.');
    }

    public function test_the_border_sees_every_way_of_naming_a_class(): void
    {
        $code = <<<'PHP'
            <?php
            namespace App\Modules\Consent\X;
            use App\Modules\A\One;
            use App\Modules\B\{Two, Deep\Three as T};
            use function App\Support\four;
            // App\Modules\Comment\Ignored
            $a = new \App\Modules\C\Five;
            $b = 'App\Modules\D\Six';
            $c = "\\App\\Modules\\E\\Seven";
            use App\Modules;
            PHP;

        $this->assertSame([
            'App\Modules', 'App\Modules\A\One', 'App\Modules\B\Deep\Three', 'App\Modules\B\Two', 'App\Modules\C\Five',
            'App\Modules\D\Six', 'App\Modules\E\Seven', 'App\Support\four',
        ], self::namesIn($code));
    }

    /**
     * Every App\… name in the code: imports (grouped ones too), full names, and names in strings. Comments don't count.
     *
     * @return list<string>
     */
    private static function namesIn(string $code): array
    {
        $names = [];
        $group = null; // the part before "{" while inside a grouped import
        $before = null;
        $skipAlias = false;
        foreach (\PhpToken::tokenize($code) as $token) {
            if ($token->isIgnorable()) {
                continue;
            }
            if ($token->is('{') && $before?->is(T_NS_SEPARATOR) && $group === null) {
                $group = $names === [] ? null : array_pop($names).'\\';
            } elseif ($group !== null && $token->is('}')) {
                $group = null;
            } elseif ($group !== null && $token->is(T_AS)) {
                $skipAlias = true;
            } elseif ($group !== null && $token->is([T_STRING, T_NAME_QUALIFIED])) {
                if (! $skipAlias) {
                    $names[] = $group.$token->text;
                }
                $skipAlias = false;
            } elseif ($token->is([T_NAME_QUALIFIED, T_NAME_FULLY_QUALIFIED]) && ! $before?->is(T_NAMESPACE)) {
                $names[] = ltrim($token->text, '\\');
            } elseif ($token->is([T_CONSTANT_ENCAPSED_STRING, T_ENCAPSED_AND_WHITESPACE])) {
                $text = ltrim(str_replace('\\\\', '\\', trim($token->text, '\'"')), '\\');
                if (preg_match('/^App\\\\[A-Za-z0-9_\\\\]+/', $text, $found) === 1) {
                    $names[] = $found[0];
                }
            }
            $before = $token;
        }
        $names = array_values(array_unique(array_filter($names, fn (string $n): bool => str_starts_with($n, 'App\\'))));
        sort($names);

        return $names;
    }

    private function root(): string
    {
        return dirname(__DIR__, 3);
    }

    /** @return list<string> paths from the program's folder */
    private function phpFiles(string $folder): array
    {
        $files = [];
        foreach (new RecursiveIteratorIterator(new RecursiveDirectoryIterator($this->root().'/'.$folder, \FilesystemIterator::SKIP_DOTS)) as $file) {
            if ($file->getExtension() === 'php') {
                $files[] = substr($file->getPathname(), strlen($this->root()) + 1);
            }
        }
        sort($files);
        $this->assertNotEmpty($files, "no code found in $folder");

        return $files;
    }
}
