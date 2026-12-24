<?php

namespace App\Services;

use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Enums\PaymentStatus;
use App\Events\OrderStatusChanged;
use App\Models\Cart;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/** Turns the customer's server-side cart into an order, atomically. */
class OrderService
{
    public function __construct(
        private PricingService $pricing,
        private NotificationService $notifications,
        private PaymentService $payments,
    ) {}

    /**
     * @param  array{payment_method:string, customer_note?:string}  $data
     * @return array{0: Order, 1: bool} [order, wasCreated]
     */
    public function place(User $customer, array $data, ?string $idempotencyKey): array
    {
        // Duplicate submission (double tap / network retry) -> return the original order.
        if ($idempotencyKey && $existing = $this->findByKey($customer, $idempotencyKey)) {
            return [$existing, false];
        }

        $payment = PaymentMethod::from($data['payment_method']);
        $this->assertPaymentAvailable($payment);

        try {
            $order = DB::transaction(fn () => $this->createFromCart($customer, $data, $payment, $idempotencyKey));
        } catch (UniqueConstraintViolationException $e) {
            // A concurrent request with the same idempotency key won the race.
            if ($idempotencyKey && $existing = $this->findByKey($customer, $idempotencyKey)) {
                return [$existing, false];
            }
            throw $e;
        }

        $order->load('store');
        // KHQR / card orders reach the store only once the payment is confirmed (PaymentService::markPaid).
        if (! $payment->isOnline()) {
            $this->notifications->newOrderForStore($order);
        }
        ActivityLogger::log('order.created', "Order {$order->order_number} placed", $order, ['total' => $order->total]);
        event(new OrderStatusChanged($order, null, $order->status->value));

        return [$order, true];
    }

    private function createFromCart(User $customer, array $data, PaymentMethod $payment, ?string $key): Order
    {
        $cart = Cart::where('user_id', $customer->id)->lockForUpdate()->first();
        $items = $cart?->items()->get() ?? collect();

        if ($items->isEmpty()) {
            throw ValidationException::withMessages(['cart' => 'Your cart is empty.']);
        }

        $store = $cart->store()->lockForUpdate()->first();
        if (! $store || ! $store->isAcceptingOrders()) {
            throw ValidationException::withMessages(['store' => ($store->name ?? 'This store').' is closed and cannot take orders right now.']);
        }

        // Lock product rows so concurrent orders cannot oversell stock.
        $products = Product::whereIn('id', $items->pluck('product_id'))
            ->where('store_id', $store->id)
            ->lockForUpdate()
            ->get()
            ->keyBy('id');

        $subtotal = 0.0;
        $lines = [];
        foreach ($items as $item) {
            $product = $products->get($item->product_id);
            if (! $product || ! $product->canFulfil($item->quantity)) {
                $name = $product->name ?? 'An item';
                throw ValidationException::withMessages(['cart' => "$name is unavailable or out of stock. Please update your cart."]);
            }
            $lineTotal = round((float) $product->price * $item->quantity, 2);
            $subtotal += $lineTotal;
            $lines[] = [$product, $item, $lineTotal];
        }
        $subtotal = round($subtotal, 2);

        $min = $this->pricing->minimumOrder();
        if ($min > 0 && $subtotal < $min) {
            throw ValidationException::withMessages(['cart' => 'Minimum order is $'.number_format($min, 2).'.']);
        }

        $order = Order::create([
            'order_number' => $this->generateOrderNumber(),
            'customer_id' => $customer->id,
            'store_id' => $store->id,
            'payment_method' => $payment,
            'payment_status' => PaymentStatus::Unpaid,
            'status' => $payment->isOnline() ? OrderStatus::AwaitingPayment : OrderStatus::Pending,
            'subtotal' => $subtotal,
            'total' => $subtotal,
            'customer_note' => $data['customer_note'] ?? null,
            'pickup_code' => (string) random_int(1000, 9999),
            'idempotency_key' => $key,
        ]);

        foreach ($lines as [$product, $item, $lineTotal]) {
            $order->items()->create([
                'product_id' => $product->id,
                'product_name' => $product->name,
                'unit_price' => $product->price,
                'quantity' => $item->quantity,
                'line_total' => $lineTotal,
                'note' => $item->note,
            ]);
            if ($product->stock_quantity !== null) {
                $product->decrement('stock_quantity', $item->quantity);
            }
        }

        // Cash is recorded now and confirmed at hand-over; online payment sessions are opened by PaymentService::start().
        if ($payment->isCash()) {
            $order->payments()->create([
                'method' => $payment,
                'amount' => $order->total,
                'status' => PaymentStatus::Pending,
                'provider' => 'cash',
            ]);
        }

        $order->statusLogs()->create([
            'to_status' => $order->status->value,
            'changed_by' => $customer->id,
            'note' => $payment->isOnline() ? 'Order placed, waiting for '.$payment->label().' payment' : 'Order placed',
        ]);

        $cart->items()->delete();
        $cart->update(['store_id' => null]);

        return $order;
    }

    private function assertPaymentAvailable(PaymentMethod $payment): void
    {
        if ($payment->isOnline() && ! $this->payments->gateway()) {
            // No provider configured: never accept an online order we cannot really charge.
            throw ValidationException::withMessages(['payment_method' => $payment->label().' payment is not available right now. Please pay with cash.']);
        }
    }

    private function findByKey(User $customer, string $key): ?Order
    {
        return Order::where('customer_id', $customer->id)->where('idempotency_key', $key)->first();
    }

    private function generateOrderNumber(): string
    {
        do {
            $number = 'RE-'.now()->format('ymd').'-'.strtoupper(Str::random(4));
        } while (Order::where('order_number', $number)->exists());

        return $number;
    }
}
