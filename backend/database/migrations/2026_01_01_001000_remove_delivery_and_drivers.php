<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * RUPP Eat is pickup only: no classroom delivery and no drivers.
 *
 * Existing orders are kept. Delivered orders become picked up, and deliveries still in progress go back to
 * "ready" so the store can hand the food over. Orders not paid yet no longer include the delivery fee. Paid and closed
 * orders keep the total that was charged.
 */
return new class extends Migration
{
    public function up(): void
    {
        DB::table('orders')->where('status', 'delivered')->update(['status' => 'picked_up']);
        DB::table('orders')->whereIn('status', ['driver_assigned', 'on_the_way'])->update(['status' => 'ready']);
        DB::table('orders')->where('payment_method', 'cash_on_delivery')->update(['payment_method' => 'cash_on_pickup']);
        DB::table('payments')->where('method', 'cash_on_delivery')->update(['method' => 'cash_on_pickup']);

        DB::table('order_status_logs')->whereIn('to_status', ['driver_assigned', 'on_the_way'])->delete();
        DB::table('order_status_logs')->where('to_status', 'delivered')->update(['from_status' => 'ready', 'to_status' => 'picked_up']);

        Schema::dropIfExists('delivery_status_logs');
        Schema::dropIfExists('delivery_declines');
        Schema::dropIfExists('deliveries');

        $unpaid = fn () => DB::table('orders')->where('payment_status', 'unpaid')->whereColumn('total', '<>', 'subtotal');
        DB::table('payments')->where('status', 'pending')->whereIn('order_id', $unpaid()->select('id'))
            ->update(['amount' => DB::raw('(SELECT subtotal FROM orders WHERE orders.id = payments.order_id)')]);
        $unpaid()->update(['total' => DB::raw('subtotal')]);

        // Dropping the columns also drops their indexes, foreign keys and CHECK constraints (PostgreSQL).
        Schema::table('orders', fn ($table) => $table->dropColumn([
            'driver_id', 'fulfillment_method', 'delivery_fee', 'classroom_id', 'delivery_location', 'delivery_instructions',
        ]));
        DB::statement('ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_amounts_check');
        DB::statement('ALTER TABLE orders ADD CONSTRAINT orders_amounts_check CHECK (subtotal >= 0 AND total >= 0)');

        Schema::dropIfExists('classrooms');
        Schema::dropIfExists('floors');
        Schema::dropIfExists('driver_profiles');

        $driverRole = DB::table('roles')->where('name', 'driver')->value('id');
        if ($driverRole) {
            $driverIds = DB::table('users')->where('role_id', $driverRole)->pluck('id');
            DB::table('personal_access_tokens')->whereIn('tokenable_id', $driverIds)->delete();
            DB::table('users')->where('role_id', $driverRole)->delete();
            DB::table('roles')->where('id', $driverRole)->delete();
        }

        DB::table('system_settings')->whereIn('key', [
            'delivery_fee', 'free_delivery_threshold', 'delivery_enabled', 'max_active_deliveries_per_driver',
        ])->delete();
        DB::table('announcements')->where('audience', 'drivers')->orWhere('title', 'Free delivery over $10')->delete();
        DB::table('announcements')->where('title', 'Welcome to RUPP Eat!')->update([
            'body' => 'Order ahead from campus stores, skip the queue, and pick up your food when it is ready.',
        ]);
    }

    public function down(): void
    {
        throw new RuntimeException('The delivery feature was removed for good. Restore a database backup to go back.');
    }
};
