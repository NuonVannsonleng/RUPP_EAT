<?php

namespace App\Enums;

enum OrderStatus: string
{
    case AwaitingPayment = 'awaiting_payment'; // KHQR / card order not paid yet; stores do not see it
    case Pending = 'pending';
    case Accepted = 'accepted';
    case Preparing = 'preparing';
    case Ready = 'ready';
    case PickedUp = 'picked_up';
    case Rejected = 'rejected';
    case Cancelled = 'cancelled';

    /** Statuses after which nothing can change. */
    public function isFinal(): bool
    {
        return in_array($this, [self::PickedUp, self::Rejected, self::Cancelled], true);
    }

    public function isCompleted(): bool
    {
        return $this === self::PickedUp;
    }

    public static function active(): array
    {
        return [self::Pending, self::Accepted, self::Preparing, self::Ready];
    }

    public function label(): string
    {
        return match ($this) {
            self::AwaitingPayment => 'Waiting for payment',
            self::Pending => 'Pending confirmation',
            self::Accepted => 'Accepted',
            self::Preparing => 'Preparing',
            self::Ready => 'Ready for pickup',
            self::PickedUp => 'Picked up',
            self::Rejected => 'Rejected',
            self::Cancelled => 'Cancelled',
        };
    }
}
