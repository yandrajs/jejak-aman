<?php

namespace Database\Seeders;

use App\Models\Mountain;
use App\Models\MountainRoute;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        User::updateOrCreate(
            ['email' => 'admin@jejakaman.test'],
            [
                'name' => 'Operator Basecamp',
                'password' => Hash::make('password'),
                'role' => 'admin',
                'phone' => '0800000000',
            ]
        );

        User::updateOrCreate(
            ['email' => 'user@jejakaman.test'],
            [
                'name' => 'Pendaki Demo',
                'password' => Hash::make('password'),
                'role' => 'user',
                'device_id' => 'DEMO-DEVICE-001',
            ]
        );

        $mountain = Mountain::updateOrCreate(
            ['slug' => 'gunung-demo'],
            [
                'name' => 'Gunung Demo',
                'description' => 'Data gunung untuk pengujian sistem.',
                'latitude' => -6.0000000,
                'longitude' => 106.0000000,
                'is_active' => true,
            ]
        );

        MountainRoute::updateOrCreate(
            ['mountain_id' => $mountain->id, 'name' => 'Jalur Utama'],
            [
                'description' => 'Jalur demo untuk Postman.',
                'distance_km' => 8.50,
                'estimated_hours' => 6,
                'is_active' => true,
            ]
        );
    }
}
