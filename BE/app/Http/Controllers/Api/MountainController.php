<?php
namespace App\Http\Controllers\Api;
use App\Http\Controllers\Controller;
use App\Models\Mountain;
use App\Support\ApiResponse;
class MountainController extends Controller {
    public function index() {
        $mountains = Mountain::query()->where('is_active', true)->with(['routes' => fn($q) => $q->where('is_active', true)->select('id','mountain_id','name','description','distance_km','estimated_hours')])->select('id','name','slug','description','latitude','longitude')->orderBy('name')->get();
        return ApiResponse::success('Daftar gunung berhasil diambil.', $mountains);
    }
}
