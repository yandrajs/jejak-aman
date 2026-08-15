<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\LoginRequest;
use App\Http\Requests\RegisterRequest;
use App\Models\User;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
public function register(RegisterRequest $request) 
{
    try {
        $user = User::create($request->validated() + ['role' => 'user']);
        $token = $user->createToken('mobile')->plainTextToken;

        return ApiResponse::success('Registrasi berhasil.', [
            'user' => $user,
            'token' => $token,
            'token_type' => 'Bearer',
        ], 201);

    } catch (\Exception $e) {
        // Mengembalikan respons gagal jika terjadi error sistem atau database
        return ApiResponse::error('Registrasi gagal. Silakan coba lagi.', [
            'error' => $e->getMessage() // Hapus baris ini di production demi keamanan
        ], 500);
    }
}
            

    public function login(LoginRequest $request)
    {
        $user = User::where('email', $request->validated('email'))->first();

        if (!$user || !Hash::check($request->validated('password'), $user->password)) {
            return ApiResponse::error('Email atau password salah.', 401);
        }

        if ($request->filled('device_id')) {
            $user->update(['device_id' => $request->string('device_id')->toString()]);
        }

        $token = $user->createToken($user->role === 'admin' ? 'admin-web' : 'mobile')->plainTextToken;

        return ApiResponse::success('Login berhasil.', [
            'user' => $user->fresh(),
            'token' => $token,
            'token_type' => 'Bearer',
        ]);
    }

    public function me(Request $request)
    {
        return ApiResponse::success('Data pengguna berhasil diambil.', [
            'user' => $request->user(),
        ]);
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()?->delete();
        return ApiResponse::success('Logout berhasil.');
    }

    public function update(Request $request)
    {
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'max:100'],
            'phone' => ['nullable', 'string', 'max:30'],
            'device_id' => ['nullable', 'string', 'max:120'],
        ]);
        $request->user()->update($data);
        return ApiResponse::success('Profil berhasil diperbarui.', ['user' => $request->user()->fresh()]);
    }
}
