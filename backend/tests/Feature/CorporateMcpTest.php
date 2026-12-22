<?php

use App\Models\FleetCar;

/** A request of the 2026-07-28 revision: version and capabilities in the body, method and tool name in the headers. */
function mcpModern($test, string $key, string $method, array $params = [], array $headers = [])
{
    $params['_meta'] = ['io.modelcontextprotocol/protocolVersion' => '2026-07-28', 'io.modelcontextprotocol/clientCapabilities' => (object) []];

    return $test->postJson('/api/corporate/mcp', ['jsonrpc' => '2.0', 'id' => 7, 'method' => $method, 'params' => $params], $headers + [
        'Authorization' => 'Bearer '.$key, 'MCP-Protocol-Version' => '2026-07-28', 'Mcp-Method' => $method] + (isset($params['name']) ? ['Mcp-Name' => $params['name']] : []));
}

function mcpLegacy($test, string $key, array $message, array $headers = [])
{
    return $test->postJson('/api/corporate/mcp', ['jsonrpc' => '2.0'] + $message, $headers + ['Authorization' => 'Bearer '.$key]);
}

it('serves clients of the 2026-07-28 revision', function () {
    $f = cwFleet(10, 4);
    $key = $f['corp']->api_token;

    mcpModern($this, $key, 'server/discover')->assertOk()->assertJsonPath('result.resultType', 'complete')
        ->assertJsonPath('result.supportedVersions.0', '2026-07-28')->assertJsonPath('id', 7);
    $tools = mcpModern($this, $key, 'tools/list')->assertOk()->json('result.tools');
    expect(collect($tools)->pluck('name')->all())->toBe(['list_vehicles', 'get_vehicle', 'list_packages', 'get_balance', 'add_vehicle', 'update_vehicle', 'set_vehicle_blocked']);

    mcpModern($this, $key, 'tools/call', ['name' => 'get_vehicle', 'arguments' => ['ref' => 'AA123BB']])->assertOk()
        ->assertJsonPath('result.isError', false)->assertJsonPath('result.structuredContent.vehicle.washes', 4);
    mcpModern($this, $key, 'tools/call', ['name' => 'set_vehicle_blocked', 'arguments' => ['ref' => 'AA123BB', 'blocked' => true]])->assertOk()
        ->assertJsonPath('result.structuredContent.status', 'blocked');
    mcpModern($this, $key, 'tools/call', ['name' => 'update_vehicle', 'arguments' => ['ref' => 'AA123BB', 'washes' => 99]])->assertOk()
        ->assertJsonPath('result.isError', true)->assertJsonPath('result.structuredContent.error_code', 'washes_not_enough');
    expect($f['car']->fresh()->status)->toBe('blocked');
    mcpModern($this, $key, 'tools/call', ['name' => 'list_vehicles', 'arguments' => ['status' => 'active']])->assertJsonCount(0, 'result.structuredContent.vehicles');
});

it('refuses modern requests whose headers and body differ', function () {
    $key = cwFleet()['corp']->api_token;

    mcpModern($this, $key, 'tools/list', [], ['Mcp-Method' => 'tools/call'])->assertStatus(400)->assertJsonPath('error.code', -32020);
    mcpModern($this, $key, 'tools/call', ['name' => 'get_balance'], ['Mcp-Name' => 'add_vehicle'])->assertStatus(400)->assertJsonPath('error.code', -32020);
    mcpModern($this, $key, 'tools/call', ['name' => 'get_balance'], ['Mcp-Name' => '=?base64?'.base64_encode('get_balance').'?='])->assertOk();
    mcpModern($this, $key, 'tools/list', [], ['MCP-Protocol-Version' => '2025-11-25'])->assertStatus(400)->assertJsonPath('error.code', -32020);
    mcpLegacy($this, $key, ['id' => 1, 'method' => 'tools/list'], ['MCP-Protocol-Version' => '1900-01-01'])->assertStatus(400)
        ->assertJsonPath('error.code', -32022)->assertJsonPath('error.data.supported.0', '2026-07-28');
    mcpModern($this, $key, 'resources/list')->assertNotFound()->assertJsonPath('error.code', -32601);
    mcpModern($this, $key, 'tools/list', [], ['Origin' => 'https://evil.example'])->assertForbidden();
});

it('serves clients that still open with initialize', function () {
    $key = cwFleet()['corp']->api_token;

    mcpLegacy($this, $key, ['id' => 1, 'method' => 'initialize', 'params' => ['protocolVersion' => '2025-06-18', 'capabilities' => (object) [], 'clientInfo' => ['name' => 'x', 'version' => '1']]])
        ->assertOk()->assertJsonPath('result.protocolVersion', '2025-06-18')->assertJsonPath('result.serverInfo.name', 'autopass');
    mcpLegacy($this, $key, ['method' => 'notifications/initialized'], ['MCP-Protocol-Version' => '2025-06-18'])->assertStatus(202);
    mcpLegacy($this, $key, ['id' => 'a', 'method' => 'tools/list'], ['MCP-Protocol-Version' => '2025-06-18'])->assertOk()->assertJsonCount(7, 'result.tools')
        ->assertJsonMissingPath('result.resultType');
    mcpLegacy($this, $key, ['id' => 2, 'method' => 'ping'])->assertOk();
    $this->getJson('/api/corporate/mcp', ['Authorization' => 'Bearer '.$key])->assertStatus(405);
    $this->postJson('/api/corporate/mcp', ['jsonrpc' => '2.0', 'id' => 1, 'method' => 'ping'])->assertUnauthorized();
});

it('offers no way to delete a car and refuses unknown arguments', function () {
    $f = cwFleet();
    $key = $f['corp']->api_token;

    mcpModern($this, $key, 'tools/call', ['name' => 'delete_vehicle', 'arguments' => ['ref' => 'AA123BB']])->assertStatus(400)->assertJsonPath('error.code', -32602);
    foreach ([['ref' => 'AA123BB', 'delete' => true], ['washes' => 1], ['ref' => 'AA123BB', 'washes' => '1']] as $arguments) {
        mcpModern($this, $key, 'tools/call', ['name' => 'update_vehicle', 'arguments' => $arguments])->assertOk()->assertJsonPath('result.isError', true);
    }
    expect(FleetCar::query()->count())->toBe(1);
});

it('adds a car through the sandbox without saving it', function () {
    fakeYearCatalog();
    $corp = cwFleet()['corp'];
    mcpModern($this, $corp->testToken(), 'tools/call', ['name' => 'add_vehicle', 'arguments' => ['plate' => 'SA101SA', 'brand' => 'Toyota', 'model' => 'Avensis',
        'year' => 2021, 'body_type' => 'suv', 'phone' => '555 12 34 56', 'driver_name' => 'Gio', 'driver_surname' => 'Beridze']])
        ->assertOk()->assertJsonPath('result.structuredContent.added', 1);
    expect(FleetCar::query()->count())->toBe(1);
});
