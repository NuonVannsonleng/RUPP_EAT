<?php

namespace App\Enums;

enum PaymentMethod: string
{
    case CashOnPickup = 'cash_on_pickup';
    case Khqr = 'khqr';
    case Card = 'card';

    public function isCash(): bool
    {
        return $this === self::CashOnPickup;
    }

    /** Paid in the app before the store sees the order (through the payment provider). */
    public function isOnline(): bool
    {
        return ! $this->isCash();
    }

    public function label(): string
    {
        return match ($this) {
            self::CashOnPickup => 'Cash on pickup',
            self::Khqr => 'KHQR',
            self::Card => 'Credit / debit card',
        };
    }
}
