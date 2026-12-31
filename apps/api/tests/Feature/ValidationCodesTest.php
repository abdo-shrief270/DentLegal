<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Support\Api\ErrorRenderer;
use App\Support\Api\FieldErrors;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

/** `error.details.codes` is added to every validation error; the messages stay where they were. */
class ValidationCodesTest extends TestCase
{
    /** @param array<string, mixed> $data @param array<string, mixed> $rules */
    private function render(array $data, array $rules): array
    {
        try {
            Validator::make($data, $rules)->validate();
        } catch (ValidationException $e) {
            return (array) ErrorRenderer::toResponse($e)->getData(true);
        }
        $this->fail('expected a validation error');
    }

    public function test_rule_names_become_snake_case_codes(): void
    {
        $body = $this->render(
            ['name' => 'x', 'code' => 'lower', 'id' => 'not-a-uuid', 'pin' => 'abc', 'items' => [1, 1], 'password' => 'short'],
            [
                'missing' => ['required'], 'name' => ['string', 'min:2'], 'code' => ['regex:/^[A-Z]+$/'], 'id' => ['uuid'],
                'pin' => [function (string $a, mixed $v, \Closure $fail): void {
                    $fail('bad');
                }],
                'other' => ['required_without_all:name2,name3'], 'items.*' => ['distinct'], 'password' => [Password::min(10)],
            ],
        );

        $this->assertEquals([
            'missing' => ['required'], 'name' => ['min'], 'code' => ['invalid_format'], 'id' => ['uuid'], 'pin' => ['invalid'],
            'other' => ['required_without_all'], 'items.0' => ['distinct'], 'items.1' => ['distinct'], 'password' => ['password_weak'],
        ], $body['error']['details']['codes']);
        $this->assertSame($body['errors'], $body['error']['details']['fields']);
        $this->assertSame('validation_failed', $body['error']['code']);
    }

    public function test_failures_raised_by_code_carry_their_own_codes(): void
    {
        try {
            FieldErrors::make()->add('login', 'not_found', 'غير موجود.')->add('login', 'other', 'آخر.')->throwIfAny();
            $this->fail('expected a validation error');
        } catch (ValidationException $e) {
            $body = (array) ErrorRenderer::toResponse($e)->getData(true);
        }

        $this->assertSame(['login' => ['not_found', 'other']], $body['error']['details']['codes']);
        $this->assertSame(['login' => ['غير موجود.', 'آخر.']], $body['error']['details']['fields']);
        $this->assertSame(['login' => ['invalid']], ErrorRenderer::toResponse(ValidationException::withMessages(['login' => 'x']))->getData(true)['error']['details']['codes']);
    }

    public function test_dentlegal_endpoints_keep_their_shape_and_gain_codes(): void
    {
        $response = $this->postJson('/api/v1/auth/login', [])->assertUnprocessable()->assertJsonValidationErrors(['login', 'password']);

        $response->assertJsonPath('error.details.codes.login', ['required'])->assertJsonPath('error.details.codes.password', ['required']);
        $this->assertSame($response->json('errors'), $response->json('error.details.fields'));
    }
}
