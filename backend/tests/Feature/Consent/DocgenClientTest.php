<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Docgen\DocgenClient;
use App\Modules\Consent\Docgen\DocgenException;
use App\Modules\Consent\Docgen\OcrFields;
use Illuminate\Http\Client\Factory;
use Illuminate\Http\Client\Request as HttpRequest;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

/** docs/dental-consent-api.md §7, the internal docgen interface: requests, parsing and typed failures. */
class DocgenClientTest extends TestCase
{
    private function client(): DocgenClient
    {
        return app(DocgenClient::class);
    }

    private function failure(callable $call): DocgenException
    {
        try {
            $call();
        } catch (DocgenException $e) {
            return $e;
        }
        $this->fail('Expected a DocgenException.');
    }

    public function test_ocr_fields_sends_the_image_with_the_token_and_parses_the_five_fields(): void
    {
        Http::fake(['docgen.test/ocr/fields' => Http::response([
            'width' => 2400, 'height' => 1800,
            'fields' => [
                'full_name' => ['value' => '  اسم تجريبي  ', 'confidence' => 0.9, 'uncertain' => false, 'box' => ['x' => 0.1, 'y' => 0.2, 'w' => 0.3, 'h' => 0.05]],
                'national_id' => ['value' => '2000000001', 'confidence' => 1.7, 'uncertain' => false, 'box' => ['x' => 2, 'y' => 0, 'w' => 0.1, 'h' => 0.1]],
                'mobile' => ['value' => '+966 50 000 0107', 'confidence' => 0.85, 'uncertain' => false, 'box' => null],
                'age' => ['value' => 41, 'confidence' => 0.75, 'uncertain' => false, 'box' => null],
                'medical_file_no' => ['value' => '', 'confidence' => 0.8, 'uncertain' => false, 'box' => ['x' => 0, 'y' => 0, 'w' => 0, 'h' => 0]],
                'birth_date' => ['value' => 'never returned', 'confidence' => 1, 'uncertain' => false, 'box' => null],
            ],
        ])]);

        $result = $this->client()->ocrFields('jpeg-bytes');

        $this->assertSame([2400, 1800], [$result->width, $result->height]);
        $this->assertSame(['full_name', 'national_id', 'mobile', 'age', 'medical_file_no'], array_keys($result->fields));
        $this->assertSame(['value' => 'اسم تجريبي', 'confidence' => 0.9, 'uncertain' => false, 'box' => ['x' => 0.1, 'y' => 0.2, 'w' => 0.3, 'h' => 0.05]], $result->fields['full_name']->toArray());
        // Out-of-range numbers are clamped or dropped, never trusted.
        $this->assertSame(['value' => '2000000001', 'confidence' => 1.0, 'uncertain' => false, 'box' => null], $result->fields['national_id']->toArray());
        // An empty value is no value: uncertain, no confidence, no box.
        $this->assertSame(['value' => null, 'confidence' => 0.0, 'uncertain' => true, 'box' => null], $result->fields['medical_file_no']->toArray());
        $this->assertSame(['full_name' => 0.9, 'national_id' => 1.0, 'mobile' => 0.85, 'age' => 0.75, 'medical_file_no' => 0.0], $result->confidences());
        // A mobile that reads as a Saudi mobile is returned as 05XXXXXXXX; an age as a whole number.
        $this->assertSame(['value' => '0500000107', 'confidence' => 0.85, 'uncertain' => false, 'box' => null], $result->fields['mobile']->toArray());
        $this->assertSame(['value' => 41, 'confidence' => 0.75, 'uncertain' => false, 'box' => null], $result->fields['age']->toArray());

        Http::assertSent(fn (HttpRequest $r): bool => $r->method() === 'POST' && $r->url() === 'http://docgen.test/ocr/fields'
            && $r->hasHeader('X-Docgen-Token', 'docgen-test-token') && $r->isMultipart()
            && collect($r->data())->contains(fn (array $part): bool => $part['name'] === 'image' && $part['contents'] === 'jpeg-bytes'));
    }

    public function test_a_missing_field_comes_back_unread(): void
    {
        Http::fake(['docgen.test/ocr/fields' => Http::response(['width' => 10, 'height' => 10, 'fields' => ['full_name' => 'garbage']])]);

        $fields = $this->client()->ocrFields('x')->fields;
        foreach ($fields as $field) {
            $this->assertSame(['value' => null, 'confidence' => 0.0, 'uncertain' => true, 'box' => null], $field->toArray());
        }
    }

    public function test_an_older_docgen_without_mobile_and_age_leaves_them_unread(): void
    {
        Http::fake(['docgen.test/ocr/fields' => Http::response(['width' => 10, 'height' => 10, 'fields' => [
            'full_name' => ['value' => 'اسم تجريبي', 'confidence' => 0.9, 'uncertain' => false, 'box' => null],
        ]])]);

        $fields = $this->client()->ocrFields('x')->fields;
        $this->assertSame(['full_name', 'national_id', 'mobile', 'age', 'medical_file_no'], array_keys($fields));
        $this->assertSame('اسم تجريبي', $fields['full_name']->value);
        foreach (['mobile', 'age'] as $name) {
            $this->assertSame(['value' => null, 'confidence' => 0.0, 'uncertain' => true, 'box' => null], $fields[$name]->toArray());
        }
    }

    public function test_a_mobile_that_is_not_saudi_stays_as_read_and_uncertain_and_a_bad_age_is_unread(): void
    {
        Http::fake(['docgen.test/ocr/fields' => Http::response(['width' => 10, 'height' => 10, 'fields' => [
            'mobile' => ['value' => '0400000108', 'confidence' => 0.9, 'uncertain' => false, 'box' => null],
            'age' => ['value' => '٣٤', 'confidence' => 0.9, 'uncertain' => false, 'box' => null],
        ]])]);
        $fields = $this->client()->ocrFields('x')->fields;
        $this->assertSame(['0400000108', true], [$fields['mobile']->value, $fields['mobile']->uncertain]);
        $this->assertSame(34, $fields['age']->value);

        // Never guessed: anything but whole years 0–120 (a birth date, words) is unread.
        foreach (['150', '12/03/1990', 'thirty', -3] as $age) {
            $read = OcrFields::fromArray(['fields' => ['age' => ['value' => $age, 'confidence' => 0.9, 'uncertain' => false, 'box' => null]]]);
            $this->assertSame(['value' => null, 'confidence' => 0.0, 'uncertain' => true, 'box' => null], $read->fields['age']->toArray());
        }
    }

    public function test_render_pdf_posts_the_html_and_returns_the_bytes(): void
    {
        Http::fake(['docgen.test/pdf/render' => Http::response("%PDF-1.7\nsynthetic", 200, ['Content-Type' => 'application/pdf'])]);

        $this->assertSame("%PDF-1.7\nsynthetic", $this->client()->renderPdf('<html><body>نموذج</body></html>'));
        Http::assertSent(fn (HttpRequest $r): bool => $r->url() === 'http://docgen.test/pdf/render'
            && $r->data() === ['html' => '<html><body>نموذج</body></html>', 'base_url' => null]
            && $r->hasHeader('X-Docgen-Token', 'docgen-test-token'));
    }

    public function test_render_pdf_refuses_a_body_that_is_not_a_pdf(): void
    {
        Http::fake(['docgen.test/pdf/render' => Http::response('<html>error</html>', 200)]);

        $e = $this->failure(fn () => $this->client()->renderPdf('<p>x</p>'));
        $this->assertSame([DocgenException::UNAVAILABLE, false], [$e->errorCode, $e->retryable]);
    }

    public function test_health(): void
    {
        Http::fake(['docgen.test/health' => Http::response(['status' => 'ok', 'mode' => 'docgen', 'tesseract' => '5.3', 'weasyprint' => '63.0'])]);

        $this->assertSame('ok', $this->client()->health()['status']);
    }

    public function test_failures_are_typed(): void
    {
        $cases = [
            [Http::failedConnection('Could not resolve host: docgen'), DocgenException::UNAVAILABLE, true],
            [Http::failedConnection('Operation timed out after 40000 milliseconds'), DocgenException::UNAVAILABLE, true],
            [Http::response(['error' => 'x'], 500), DocgenException::UNAVAILABLE, true],
            [Http::response(['error' => 'x'], 503), DocgenException::UNAVAILABLE, true],
            [Http::response(['error' => 'x'], 401), DocgenException::UNAVAILABLE, false],
            [Http::response(['error' => 'x'], 422), DocgenException::UNREADABLE_IMAGE, false],
            [Http::response(['error' => 'x'], 413), DocgenException::UNREADABLE_IMAGE, false],
            [Http::response(['no' => 'fields']), DocgenException::UNAVAILABLE, false],
        ];
        foreach ($cases as $i => [$response, $code, $retryable]) {
            $this->app->forgetInstance(Factory::class);
            Http::clearResolvedInstances();
            Http::fake(['docgen.test/*' => $response]);

            $e = $this->failure(fn () => $this->client()->ocrFields('x'));
            $this->assertSame([$code, $retryable], [$e->errorCode, $e->retryable], "case {$i}");
            $this->assertStringNotContainsString('"error"', $e->getMessage());
        }
    }

    public function test_health_failure_is_typed(): void
    {
        Http::fake(['docgen.test/*' => Http::failedConnection()]);

        $this->assertSame(DocgenException::UNAVAILABLE, $this->failure(fn () => $this->client()->health())->errorCode);
    }
}
