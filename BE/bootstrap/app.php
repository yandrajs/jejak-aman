<?php

use App\Http\Middleware\ApiLogger;
use App\Http\Middleware\RequestContext;
use App\Http\Middleware\RoleMiddleware;
use App\Support\ApiResponse;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) {
        $middleware->alias([
            'role' => RoleMiddleware::class,
        ]);

        $middleware->appendToGroup('api', [
            RequestContext::class,
            ApiLogger::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions) {
        $exceptions->render(function (ValidationException $e, Request $request) {
            if ($request->is('api/*')) {
                return ApiResponse::error(
                    'Validasi gagal.',
                    422,
                    $e->errors(),
                    ['request_id' => $request->attributes->get('request_id')]
                );
            }
        });

        $exceptions->render(function (Throwable $e, Request $request) {
            if (!$request->is('api/*')) return null;

            $status = $e instanceof HttpExceptionInterface ? $e->getStatusCode() : 500;

            return ApiResponse::error(
                $status === 500 ? 'Terjadi kesalahan internal pada server.' : ($e->getMessage() ?: 'Request gagal.'),
                $status,
                app()->hasDebugModeEnabled() ? ['exception' => $e::class] : null,
                ['request_id' => $request->attributes->get('request_id')]
            );
        });
    })->create();
