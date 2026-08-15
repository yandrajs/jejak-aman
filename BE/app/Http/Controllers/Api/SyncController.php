<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\SyncContactsRequest;
use App\Http\Requests\SyncLocationsRequest;
use App\Models\BluetoothContact;
use App\Models\Expedition;
use App\Models\Location;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class SyncController extends Controller
{
    public function locations(SyncLocationsRequest $request)
    {
        $expedition = Expedition::findOrFail($request->integer('expedition_id'));
        if ($expedition->user_id !== $request->user()->id && $request->user()->role !== 'admin') {
            return ApiResponse::error('Anda tidak dapat mengirim data untuk pendakian ini.', 403);
        }

        $rows = collect($request->validated('locations'))->map(fn($row) => [
            'expedition_id' => $expedition->id,
            'user_id' => $request->user()->id,
            'latitude' => $row['latitude'],
            'longitude' => $row['longitude'],
            'accuracy' => $row['accuracy'] ?? null,
            'recorded_at' => $row['recorded_at'],
            'created_at' => now(),
            'updated_at' => now(),
        ])->all();

        DB::table('locations')->insert($rows);

        return ApiResponse::success('Data lokasi berhasil disinkronkan.', [
            'received' => count($rows),
        ], 201);
    }

    public function contacts(SyncContactsRequest $request)
    {
        $expedition = Expedition::findOrFail($request->integer('expedition_id'));
        if ($expedition->user_id !== $request->user()->id && $request->user()->role !== 'admin') {
            return ApiResponse::error('Anda tidak dapat mengirim data untuk pendakian ini.', 403);
        }

        $rows = collect($request->validated('contacts'))->map(fn($row) => [
            'expedition_id' => $expedition->id,
            'user_id' => $request->user()->id,
            'device_id' => $row['device_id'],
            'detected_at' => $row['detected_at'],
            'rssi' => $row['rssi'] ?? null,
            'created_at' => now(),
            'updated_at' => now(),
        ])->all();

        DB::table('bluetooth_contacts')->insert($rows);

        return ApiResponse::success('Data kontak BLE berhasil disinkronkan.', [
            'received' => count($rows),
        ], 201);
    }
}
