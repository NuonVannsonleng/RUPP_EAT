<?php

namespace App\Services;

use App\Models\SystemSetting;

/** All money is computed on the server from database prices. Clients never send prices. */
class PricingService
{
    public function minimumOrder(): float
    {
        return (float) SystemSetting::get('min_order_amount', 0);
    }
}
