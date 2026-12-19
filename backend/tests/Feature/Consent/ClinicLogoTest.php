<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Logos\SvgRasterizer;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicLogo;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Identity\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Testing\TestResponse;
use Symfony\Component\Process\ExecutableFinder;
use Tests\TestCase;

/** docs/dental-consent-api.md §3: logo upload, validation, SVG safety, the vault and the signed links. */
class ClinicLogoTest extends TestCase
{
    use ConsentFixtures;

    private User $owner;

    private Clinic $clinic;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('documents');
        $this->owner = User::factory()->dentist()->create();
        $this->clinic = $this->clinic($this->owner);
        $this->actAs($this->owner);
    }

    private function upload(string $contents, string $name = 'logo.png', array $extra = []): TestResponse
    {
        return $this->post("/api/v1/dc/clinics/{$this->clinic->id}/branding/logo", [
            'file' => UploadedFile::fake()->createWithContent($name, $contents), ...$extra,
        ]);
    }

    private function assertInvalid(TestResponse $response, string $reason): void
    {
        $response->assertStatus(422)->assertJsonPath('error.code', 'logo_invalid')->assertJsonPath('error.details.reason', $reason);
    }

    /** A rasteriser that records what it was asked for and paints a plain image of that size. */
    private function fakeRasterizer(): object
    {
        $fake = new class($this) implements SvgRasterizer
        {
            /** @var list<array{int, int}> */
            public array $calls = [];

            public function __construct(private readonly ClinicLogoTest $test) {}

            public function rasterize(string $svg, int $width, int $height): string
            {
                $this->calls[] = [$width, $height];

                return $this->test->paint($width, $height);
            }
        };
        $this->app->instance(SvgRasterizer::class, $fake);

        return $fake;
    }

    public function paint(int $width, int $height): string
    {
        return $this->image($width, $height);
    }

    /** Inserts a PNG text chunk (e.g. an author or a GPS note) right after the header. */
    private static function withTextChunk(string $png, string $text): string
    {
        $chunk = 'tEXt'.$text;
        $encoded = pack('N', strlen($text)).$chunk.pack('N', crc32($chunk));

        return substr($png, 0, 33).$encoded.substr($png, 33);
    }

    public function test_a_png_is_reencoded_encrypted_in_the_vault_and_served_behind_a_signed_link(): void
    {
        $source = self::withTextChunk($this->image(800, 240), "Author\0Synthetic Person");

        $logo = $this->upload($source, 'logo.png', ['activate' => '1'])->assertCreated()
            ->assertJsonPath('data.width_px', 800)->assertJsonPath('data.height_px', 240)->assertJsonPath('data.original_mime', 'image/png')
            ->json('data');

        $row = ClinicLogo::query()->with('file')->findOrFail($logo['id']);
        $file = ConsentFile::query()->findOrFail($row->file_id);
        $this->assertSame('logo', $file->kind->value);
        $this->assertNull($file->consent_id);
        $this->assertSame($this->clinic->id, $file->clinic_id);
        $this->assertSame('image/png', $file->mime);
        $this->assertStringStartsWith('consent/', $file->storage_key);
        // Encrypted at rest: neither the PNG signature nor the text is on disk.
        $stored = (string) Storage::disk('documents')->get($file->storage_key);
        $this->assertStringNotContainsString("\x89PNG", $stored);
        $this->assertSame($logo['id'], $this->clinic->refresh()->active_logo_id);
        $this->assertDatabaseHas('audit_logs', ['action' => 'dc.logo.uploaded', 'subject_id' => $logo['id']]);

        // The signed link returns a clean PNG of the same size, without the text chunk.
        $this->app['auth']->forgetGuards();
        $served = $this->get($logo['url'])->assertOk()->assertHeader('Content-Type', 'image/png')->assertHeader('X-Content-Type-Options', 'nosniff');
        $bytes = (string) $served->getContent();
        $this->assertStringStartsWith("\x89PNG", $bytes);
        $this->assertStringNotContainsString('Synthetic Person', $bytes);
        $this->assertSame([800, 240], array_slice((array) getimagesizefromstring($bytes), 0, 2));
        $this->assertSame(hash('sha256', $bytes), $file->sha256);

        // Tampered or expired links are refused.
        $this->get($logo['url'].'x')->assertForbidden();
        $this->get("/api/v1/dc/logos/{$logo['id']}/file")->assertForbidden();
        $this->travel(6)->minutes();
        $this->get($logo['url'])->assertForbidden();
    }

    public function test_jpeg_and_webp_are_accepted_and_stored_as_png(): void
    {
        foreach (['jpeg' => 'image/jpeg', 'webp' => 'image/webp'] as $format => $mime) {
            $this->upload($this->image(300, 600, $format), "logo.{$format}")->assertCreated()
                ->assertJsonPath('data.original_mime', $mime)->assertJsonPath('data.width_px', 300)->assertJsonPath('data.height_px', 600);
        }
        $this->assertSame(['image/png'], ConsentFile::query()->distinct()->pluck('mime')->all());
        // Not activated unless asked.
        $this->assertNull($this->clinic->refresh()->active_logo_id);
    }

    public function test_bad_types_sizes_and_dimensions_are_refused(): void
    {
        $this->assertInvalid($this->upload($this->image(400, 400, 'gif'), 'logo.gif'), 'unsupported_type');
        $this->assertInvalid($this->upload("%PDF-1.7\nsynthetic", 'logo.png'), 'unsupported_type');
        // The name says PNG, the bytes say otherwise; and a PNG named .jpg is still a PNG.
        $this->assertInvalid($this->upload('plain text', 'logo.png'), 'unsupported_type');
        $this->upload($this->image(400, 400), 'logo.jpg')->assertCreated()->assertJsonPath('data.original_mime', 'image/png');

        $this->assertInvalid($this->upload("\x89PNG\r\n\x1a\n".str_repeat('x', 2 * 1024 * 1024)), 'too_large');
        $this->assertInvalid($this->upload($this->image(199, 120)), 'too_small');
        $this->assertInvalid($this->upload($this->image(4001, 20)), 'dimensions_too_large');
        $this->assertInvalid($this->upload("\x89PNG\r\n\x1a\nbroken"), 'unreadable');
        $this->upload($this->image(200, 50))->assertCreated();

        $this->post("/api/v1/dc/clinics/{$this->clinic->id}/branding/logo", [])->assertUnprocessable()->assertJsonPath('error.code', 'validation_failed');
        // Only the two good uploads were kept.
        $this->assertSame(2, ClinicLogo::query()->count());
    }

    public function test_an_svg_is_rasterised_to_1200_px_and_not_kept(): void
    {
        $fake = $this->fakeRasterizer();
        $svg = '<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 1000 300">'
            .'<defs><linearGradient id="g"><stop offset="0" stop-color="#123"/></linearGradient></defs>'
            .'<rect width="1000" height="300" fill="url(#g)"/><use xlink:href="#g"/></svg>';

        $logo = $this->upload($svg, 'logo.svg')->assertCreated()
            ->assertJsonPath('data.width_px', 1200)->assertJsonPath('data.height_px', 360)->assertJsonPath('data.original_mime', 'image/svg+xml')->json('data');
        $this->assertSame([[1200, 360]], $fake->calls);

        // Portrait, sized by width/height attributes.
        $this->upload('<svg xmlns="http://www.w3.org/2000/svg" width="50px" height="100"><circle r="10"/></svg>', 'tall.svg')->assertCreated()
            ->assertJsonPath('data.width_px', 600)->assertJsonPath('data.height_px', 1200);
        $this->assertInvalid($this->upload('<svg xmlns="http://www.w3.org/2000/svg" width="100%"><circle r="10"/></svg>', 'x.svg'), 'svg_no_size');

        $this->app['auth']->forgetGuards();
        $bytes = (string) $this->get($logo['url'])->assertOk()->getContent();
        $this->assertStringStartsWith("\x89PNG", $bytes);
        $this->assertStringNotContainsString('<svg', $bytes);
    }

    public function test_unsafe_svgs_are_refused_before_anything_renders_them(): void
    {
        $fake = $this->fakeRasterizer();
        $wrap = fn (string $inner, string $attrs = ''): string => '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 400 100"'.$attrs.'>'.$inner.'</svg>';
        $unsafe = [
            'script' => $wrap('<script>alert(1)</script>'),
            'event handler' => $wrap('<rect width="10" height="10"/>', ' onload="alert(1)"'),
            'entity' => '<?xml version="1.0"?><!DOCTYPE svg [<!ENTITY x SYSTEM "file:///etc/passwd">]>'.$wrap('<text>&x;</text>'),
            'doctype' => '<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">'.$wrap('<rect/>'),
            'external image' => $wrap('<image href="https://example.com/x.png" width="10" height="10"/>'),
            'external xlink' => $wrap('<image xlink:href="file:///etc/hostname" width="10" height="10"/>'),
            'external use' => $wrap('<use href="other.svg#a"/>'),
            'javascript link' => $wrap('<a href="javascript:alert(1)"><rect/></a>'),
            'svg in data uri' => $wrap('<image href="data:image/svg+xml;base64,PHN2Zz4=" width="1" height="1"/>'),
            'css url' => $wrap('<rect style="fill:url(https://example.com/p)"/>'),
            'css import' => $wrap('<style>@import url(#x);</style><rect/>'),
            'style element url' => $wrap('<style>rect{fill:url("//example.com/a")}</style><rect/>'),
            'foreign object' => $wrap('<foreignObject><div xmlns="http://www.w3.org/1999/xhtml">x</div></foreignObject>'),
            'animation' => $wrap('<a><set attributeName="href" to="javascript:alert(1)"/></a>'),
            'stylesheet pi' => '<?xml-stylesheet href="https://example.com/a.css"?>'.$wrap('<rect/>'),
        ];
        foreach ($unsafe as $why => $svg) {
            $response = $this->upload($svg, 'logo.svg');
            $this->assertSame('svg_unsafe', $response->json('error.details.reason'), $why.': '.$response->getContent());
        }
        // Not an SVG document at all.
        $this->assertInvalid($this->upload('<html><svg xmlns="http://www.w3.org/2000/svg"/></html>', 'x.svg'), 'unsupported_type');
        $this->assertInvalid($this->upload('<svg viewBox="0 0 10 10"><rect/></svg>', 'x.svg'), 'unsupported_type');

        $this->assertSame([], $fake->calls);
        $this->assertSame(0, ClinicLogo::query()->count());
        // An inline raster image is fine.
        $this->upload($wrap('<image href="data:image/png;base64,iVBORw0KGgo=" width="1" height="1"/>'), 'ok.svg')->assertCreated();
    }

    public function test_the_real_renderer_rasterises_without_reaching_outside_the_file(): void
    {
        if ((new ExecutableFinder)->find('rsvg-convert') === null) {
            $this->markTestSkipped('rsvg-convert (librsvg2-bin) is not installed here; the API image installs it.');
        }
        $svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 100"><rect width="300" height="100" fill="#0a5"/></svg>';

        $this->upload($svg, 'logo.svg')->assertCreated()->assertJsonPath('data.width_px', 1200)->assertJsonPath('data.height_px', 400);
    }

    public function test_branding_lists_logos_and_activates_only_this_clinics_own(): void
    {
        $first = $this->upload($this->image(400, 100))->assertCreated()->json('data.id');
        $second = $this->upload($this->image(500, 100))->assertCreated()->json('data.id');
        $other = $this->clinic(User::factory()->dentist()->create());
        $foreign = ClinicLogo::query()->create([
            'clinic_id' => $other->id, 'file_id' => ConsentFile::query()->findOrFail(ClinicLogo::query()->findOrFail($first)->file_id)->id,
            'width_px' => 1, 'height_px' => 1, 'original_mime' => 'image/png', 'uploaded_by' => $this->owner->id,
        ]);
        $url = "/api/v1/dc/clinics/{$this->clinic->id}/branding";

        $this->patchJson($url, ['active_logo_id' => $second, 'logo_max_height_mm' => 24])->assertOk()
            ->assertJsonPath('data.active_logo_id', $second)->assertJsonPath('data.logo_max_height_mm', 24)->assertJsonCount(2, 'data.logos');
        $this->getJson("/api/v1/dc/clinics/{$this->clinic->id}")->assertOk()
            ->assertJsonPath('data.active_logo.id', $second)->assertJsonPath('data.active_logo.width_px', 500);
        // Another clinic's logo, or one that doesn't exist, is missing like any id outside the clinic; nothing changes.
        $this->patchJson($url, ['active_logo_id' => $foreign->id])->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->patchJson($url, ['active_logo_id' => '00000000-0000-7000-8000-000000000000'])->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->assertSame($second, $this->clinic->refresh()->active_logo_id);
        $this->patchJson($url, ['active_logo_id' => 'not-a-uuid'])->assertUnprocessable()->assertJsonPath('error.details.codes.active_logo_id', ['uuid']);
        $this->patchJson($url, ['logo_max_height_mm' => 31])->assertUnprocessable();
        $this->patchJson($url, ['active_logo_id' => null])->assertOk()->assertJsonPath('data.active_logo_id', null);
        $this->assertDatabaseHas('audit_logs', ['action' => 'dc.branding.updated']);
    }
}
