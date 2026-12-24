<?php

namespace Database\Seeders;

use App\Models\SystemSetting;
use Illuminate\Database\Seeder;

class SettingSeeder extends Seeder
{
    public function run(): void
    {
        $settings = [
            ['key' => 'min_order_amount', 'value' => '0.50', 'type' => 'number', 'group' => 'orders', 'description' => 'Minimum food subtotal per order (USD).'],
            ['key' => 'support_phone', 'value' => '+855 23 883 640', 'type' => 'string', 'group' => 'general', 'description' => 'Support phone shown in the apps.'],
            ['key' => 'support_email', 'value' => 'support@rupp-eat.edu.kh', 'type' => 'string', 'group' => 'general', 'description' => 'Support email shown in the apps.'],
        ];

        foreach ($settings as $s) {
            SystemSetting::updateOrCreate(['key' => $s['key']], $s);
        }
    }
}
