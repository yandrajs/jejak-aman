<?php

namespace App\Http\Middleware;

use App\Support\ApiResponse;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class RoleMiddleware
{
    public function handle(Request $request, Closure $next, string ...$roles): Response
    {
        $user = $request->user();

        if (!$user || !in_array($user->role, $roles, true)) {
            return ApiResponse::error('Anda tidak memiliki akses ke resource ini.', 403, [
                'required_roles' => $roles,
                'current_role' => $user?->role,
            ]);
        }

        return $next($request);
    }
}
