<?php

namespace Tests\Feature\Api;

use Tests\TestCase;

class UnauthenticatedWithoutAcceptTest extends TestCase
{
    /** A client that sends no `Accept: application/json` (curl, a probe, a broken client) still gets the API's 401, not a 500. */
    public function test_an_api_request_without_accept_json_gets_401_json(): void
    {
        $response = $this->withHeaders(['Accept' => '*/*'])->get('/api/v1/dc/procedures');

        $response->assertStatus(401);
        $response->assertJsonPath('error.code', 'unauthenticated');
    }
}
