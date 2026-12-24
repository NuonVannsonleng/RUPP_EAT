<?php

namespace Database\Seeders;

use App\Models\Order;
use App\Models\Product;
use App\Models\Review;
use App\Models\Store;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * 30 days of realistic order history (for dashboards/reports) plus a few LIVE orders
 * so every role has something to act on right after seeding:
 *   - two pending orders   -> store owner can accept
 *   - one preparing order  -> store can mark ready
 *   - one ready order      -> store can confirm pickup with the student's code
 */
class OrderHistorySeeder extends Seeder
{
    private array $pipeline = ['pending', 'accepted', 'preparing', 'ready'];

    public function run(): void
    {
        mt_srand(2026);
        $customers = User::whereHas('role', fn ($q) => $q->where('name', 'customer'))->get();
        $stores = Store::with('products')->get(); // the New Food Court stores

        DB::transaction(function () use ($customers, $stores) {
            // ---------- History ----------
            for ($day = 30; $day >= 1; $day--) {
                $perDay = mt_rand(3, 8);
                for ($n = 0; $n < $perDay; $n++) {
                    $at = Carbon::today()->subDays($day)->setTime(mt_rand(7, 17), mt_rand(0, 59));
                    $roll = mt_rand(1, 100);
                    $status = $roll <= 8 ? 'cancelled' : ($roll <= 11 ? 'rejected' : null);
                    $this->makeOrder($customers->random(), $stores->random(), $at, $status);
                }
            }

            // ---------- Live orders (today) ----------
            $student = $customers->firstWhere('email', 'student@rupp.edu.kh');
            $coffee = $stores->firstWhere('slug', 'louisa-coffee');
            $udon = $stores->firstWhere('slug', 'mugiya-udon');
            $now = now();

            $this->makeOrder($customers[1], $coffee, $now->copy()->subMinutes(3), 'pending');
            $this->makeOrder($customers[2], $coffee, $now->copy()->subMinutes(2), 'pending');
            $this->makeOrder($customers[3], $udon, $now->copy()->subMinutes(12), 'preparing');
            $this->makeOrder($student, $coffee, $now->copy()->subMinutes(18), 'ready');
        });

        $this->refreshRatings();
    }

    private function makeOrder($customer, Store $store, Carbon $at, ?string $forced = null): Order
    {
        $products = $store->products->where('is_available', true)->shuffle()->take(mt_rand(1, 3));

        $subtotal = 0;
        $lines = [];
        foreach ($products as $p) {
            $qty = mt_rand(1, 2);
            $line = round((float) $p->price * $qty, 2);
            $subtotal += $line;
            $lines[] = [$p, $qty, $line];
        }

        $status = $forced ?? 'picked_up';
        $completed = $status === 'picked_up';

        $order = Order::create([
            'order_number' => 'RE-'.$at->format('ymd').'-'.strtoupper(Str::random(4)),
            'customer_id' => $customer->id,
            'store_id' => $store->id,
            'payment_method' => 'cash_on_pickup',
            'payment_status' => $completed ? 'paid' : (in_array($status, ['cancelled', 'rejected'], true) ? 'cancelled' : 'unpaid'),
            'status' => $status,
            'subtotal' => $subtotal,
            'total' => $subtotal,
            'pickup_code' => (string) mt_rand(1000, 9999),
            'accepted_at' => $status !== 'pending' && $status !== 'rejected' ? $at->copy()->addMinutes(2) : null,
            'ready_at' => $completed || $status === 'ready' ? $at->copy()->addMinutes(12) : null,
            'completed_at' => $completed ? $at->copy()->addMinutes(18) : null,
            'cancelled_at' => in_array($status, ['cancelled', 'rejected'], true) ? $at->copy()->addMinutes(3) : null,
            'cancel_reason' => match ($status) {
                'cancelled' => 'Changed my mind',
                'rejected' => 'Sold out for today',
                default => null,
            },
            'created_at' => $at,
            'updated_at' => $at,
        ]);

        foreach ($lines as [$p, $qty, $line]) {
            $order->items()->create([
                'product_id' => $p->id, 'product_name' => $p->name, 'unit_price' => $p->price,
                'quantity' => $qty, 'line_total' => $line,
            ]);
            if ($completed) {
                Product::whereKey($p->id)->increment('sold_count', $qty);
            }
        }

        $order->payments()->create([
            'method' => $order->payment_method, 'amount' => $order->total, 'provider' => 'cash',
            'status' => $completed ? 'paid' : ($order->payment_status->value === 'cancelled' ? 'cancelled' : 'pending'),
            'paid_at' => $order->completed_at, 'collected_by' => $completed ? $store->owner_id : null,
        ]);

        // Status timeline
        $path = match (true) {
            $status === 'rejected' => ['pending', 'rejected'],
            $status === 'cancelled' => ['pending', 'cancelled'],
            $completed => ['pending', 'accepted', 'preparing', 'ready', 'picked_up'],
            default => array_slice($this->pipeline, 0, array_search($status, $this->pipeline, true) + 1),
        };
        $prev = null;
        foreach ($path as $i => $s) {
            $order->statusLogs()->create(['from_status' => $prev, 'to_status' => $s, 'changed_by' => null, 'created_at' => $at->copy()->addMinutes($i * 4)]);
            $prev = $s;
        }

        if ($completed && mt_rand(1, 100) <= 40) {
            Review::create([
                'user_id' => $customer->id, 'order_id' => $order->id, 'store_id' => $store->id,
                'rating' => mt_rand(3, 5), 'comment' => ['Delicious and fast!', 'Ready right on time.', 'Good portion for the price.', null][mt_rand(0, 3)],
                'created_at' => $order->completed_at,
            ]);
        }

        return $order;
    }

    private function refreshRatings(): void
    {
        foreach (Store::all() as $store) {
            $stats = Review::where('store_id', $store->id)->whereNull('product_id')->selectRaw('AVG(rating) a, COUNT(*) c')->first();
            $store->forceFill(['rating_avg' => round((float) $stats->a, 2), 'rating_count' => (int) $stats->c])->save();
        }
    }
}
