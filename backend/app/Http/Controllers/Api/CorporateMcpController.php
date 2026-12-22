<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\CorporateMcpTools;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * POST /api/corporate/mcp: a stateless MCP server over Streamable HTTP for the company's AI assistant. It speaks the
 * 2026-07-28 revision (the version in every request) and the older ones that open with `initialize`, because clients
 * of both kinds are in use. https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/streamable-http
 */
class CorporateMcpController extends Controller
{
    private const MODERN = '2026-07-28';

    private const LEGACY = ['2025-11-25', '2025-06-18', '2025-03-26'];

    private const META = 'io.modelcontextprotocol/';

    private const INSTRUCTIONS = 'Autopass manages the car washes of a company fleet in Georgia. Read list_vehicles before changing a car. '
        .'Before adding a car or changing its driver phone, confirm with the user: the driver gets an SMS. Cars can not be deleted here.';

    public function handle(Request $request): Response
    {
        if (! $this->originAllowed($request)) {
            return $this->error(null, -32600, 'Origin is not allowed', 403);
        }
        $message = json_decode($request->getContent(), true);
        if (json_last_error() !== JSON_ERROR_NONE) {
            return $this->error(null, -32700, 'Parse error', 400);
        }
        if (! is_array($message) || ($message['jsonrpc'] ?? null) !== '2.0' || ! is_string($message['method'] ?? null)
            || ! is_array($message['params'] ?? [])) {
            return $this->error(null, -32600, 'Invalid Request', 400);
        }
        if (! array_key_exists('id', $message)) {
            // A notification: nothing here needs one, it is only taken.
            return response('', 202);
        }
        $id = $message['id'];
        if (! is_string($id) && ! is_int($id)) {
            return $this->error(null, -32600, 'Invalid Request', 400);
        }

        $method = $message['method'];
        $params = $message['params'] ?? [];
        $meta = is_array($params['_meta'] ?? null) ? $params['_meta'] : [];
        $header = $request->header('MCP-Protocol-Version');
        $modern = isset($meta[self::META.'protocolVersion'])
            || ($header !== null && ! in_array($header, self::LEGACY, true));
        if ($modern && ($refused = $this->checkModern($request, $id, $method, $params, $meta, $header))) {
            return $refused;
        }

        return match (true) {
            $method === 'initialize' && ! $modern => $this->result($id, false, [
                'protocolVersion' => in_array($params['protocolVersion'] ?? null, self::LEGACY, true) ? $params['protocolVersion'] : self::LEGACY[0],
                'capabilities' => ['tools' => (object) []],
                'serverInfo' => $this->serverInfo(),
                'instructions' => self::INSTRUCTIONS,
            ]),
            $method === 'ping' && ! $modern => $this->result($id, false, []),
            $method === 'server/discover' && $modern => $this->result($id, true, [
                'supportedVersions' => [self::MODERN, ...self::LEGACY],
                'capabilities' => ['tools' => (object) []],
                'instructions' => self::INSTRUCTIONS,
                'ttlMs' => 3600000,
                'cacheScope' => 'public',
            ]),
            $method === 'tools/list' => $this->result($id, $modern, ['tools' => CorporateMcpTools::definitions()]
                + ($modern ? ['ttlMs' => 3600000, 'cacheScope' => 'public'] : [])),
            $method === 'tools/call' => $this->call($request, $id, $modern, $params),
            default => $this->error($id, -32601, 'Method not found', $modern ? 404 : 200),
        };
    }

    private function call(Request $request, string|int $id, bool $modern, array $params): Response
    {
        $tool = collect(CorporateMcpTools::definitions())->firstWhere('name', $params['name'] ?? null);
        $arguments = $params['arguments'] ?? [];
        if (! $tool || ! is_array($arguments)) {
            return $this->error($id, -32602, $tool ? 'Invalid arguments' : 'Unknown tool', $modern ? 400 : 200);
        }
        // Wrong arguments go back as a tool result, so the assistant can read them and correct itself.
        $invalid = CorporateMcpTools::invalid($tool, $arguments);
        $result = $invalid === null
            ? CorporateMcpTools::call($tool['name'], $arguments, $request->attributes->get('corporate'))
            : ['data' => ['ok' => false, 'message' => $invalid], 'error' => true];

        return $this->result($id, $modern, [
            'content' => [['type' => 'text', 'text' => json_encode($result['data'], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES)]],
            'structuredContent' => $result['data'],
            'isError' => $result['error'],
        ]);
    }

    /** The headers repeat the body in this revision; a request where they differ is refused. */
    private function checkModern(Request $request, string|int $id, string $method, array $params, array $meta, ?string $header): ?Response
    {
        $version = $meta[self::META.'protocolVersion'] ?? null;
        if ($header === null || ($version !== null && $header !== $version)) {
            return $this->error($id, -32020, 'Header mismatch: MCP-Protocol-Version', 400);
        }
        if ($header !== self::MODERN) {
            return $this->error($id, -32022, 'Unsupported protocol version', 400,
                ['supported' => [self::MODERN, ...self::LEGACY], 'requested' => $header]);
        }
        if ($version === null || ! is_array($meta[self::META.'clientCapabilities'] ?? null)) {
            return $this->error($id, -32602, 'Missing required _meta fields: protocolVersion, clientCapabilities', 400);
        }
        if ($request->header('Mcp-Method') !== $method) {
            return $this->error($id, -32020, 'Header mismatch: Mcp-Method', 400);
        }
        if ($method === 'tools/call') {
            $name = (string) $request->header('Mcp-Name');
            if (preg_match('/^=\?base64\?(.*)\?=$/', $name, $match)) {
                $name = (string) base64_decode($match[1], true);
            }
            if ($name === '' || $name !== ($params['name'] ?? null)) {
                return $this->error($id, -32020, 'Header mismatch: Mcp-Name', 400);
            }
        }

        return null;
    }

    /** Server-side clients send no Origin; a browser page may call only from our own or an allowed site. */
    private function originAllowed(Request $request): bool
    {
        $origin = $request->header('Origin');
        if ($origin === null) {
            return true;
        }

        return in_array(rtrim($origin, '/'), [rtrim((string) config('app.url'), '/'), ...config('cors.allowed_origins', [])], true);
    }

    private function serverInfo(): array
    {
        return ['name' => 'autopass', 'title' => 'Autopass', 'version' => '1.0.0'];
    }

    private function result(string|int $id, bool $modern, array $result): Response
    {
        if ($modern) {
            $result = ['resultType' => 'complete'] + $result + ['_meta' => [self::META.'serverInfo' => $this->serverInfo()]];
        }

        return response()->json(['jsonrpc' => '2.0', 'id' => $id, 'result' => (object) $result], 200, [], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    }

    private function error(string|int|null $id, int $code, string $message, int $status, ?array $data = null): Response
    {
        return response()->json(['jsonrpc' => '2.0'] + ($id === null ? [] : ['id' => $id])
            + ['error' => ['code' => $code, 'message' => $message] + ($data === null ? [] : ['data' => $data])], $status);
    }
}
