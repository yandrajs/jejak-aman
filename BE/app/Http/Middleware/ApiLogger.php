<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

class ApiLogger
{
    public function handle(Request $request, Closure $next): Response
    {
        $started = microtime(true);

        try {
            $response = $next($request);

            Log::info('API request completed', [
                'request_id' => $request->attributes->get('request_id'),
                'method' => $request->method(),
                'path' => $request->path(),
                'status' => $response->getStatusCode(),
                'user_id' => $request->user()?->id,
                'duration_ms' => round((microtime(true) - $started) * 1000, 2),
            ]);

            return $response;
        } catch (Throwable $e) {
            Log::error('API request failed', [
                'request_id' => $request->attributes->get('request_id'),
                'method' => $request->method(),
                'path' => $request->path(),
                'user_id' => $request->user()?->id,
                'exception' => $e::class,
                'message' => $e->getMessage(),
                'duration_ms' => round((microtime(true) - $started) * 1000, 2),
            ]);

            throw $e;
        }
    }
}
