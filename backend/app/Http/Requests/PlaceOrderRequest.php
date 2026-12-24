<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

/**
 * Every order is picked up at the store. Items and prices come from the server-side cart, never from the client.
 * Send header "Idempotency-Key: <uuid>" to make retries safe.
 */
class PlaceOrderRequest extends FormRequest
{
    public function rules(): array
    {
        return [
            'payment_method' => ['required', 'in:cash_on_pickup,khqr,card'],
            'customer_note' => ['nullable', 'string', 'max:300'],
        ];
    }
}
