# RUPP Eat — Database design (PostgreSQL)

All primary keys are **UUIDs** (`HasUuids`). Money is `numeric(10,2)` in USD. Timestamps use the
`Asia/Phnom_Penh` timezone. Soft deletes on `users`, `stores`, `products`, `faculties`, `buildings`
so order history never loses its references.

Migrations: [`backend/database/migrations`](../backend/database/migrations) · Seeders: [`backend/database/seeders`](../backend/database/seeders)

## Entity–relationship diagram

```mermaid
erDiagram
    roles ||--o{ users : "has"
    users ||--o{ stores : "owns"
    stores ||--o{ store_staff : ""
    users ||--o{ store_staff : "works at"
    users ||--o{ store_applications : "applies"

    faculties ||--o{ buildings : ""
    buildings ||--o{ stores : "located in"

    product_categories ||--o{ products : ""
    stores ||--o{ products : "sells"

    users ||--o| carts : ""
    carts ||--o{ cart_items : ""
    products ||--o{ cart_items : ""

    users ||--o{ orders : "places (customer)"
    stores ||--o{ orders : "receives"
    orders ||--|{ order_items : ""
    products ||--o{ order_items : ""
    orders ||--o{ order_status_logs : "timeline"
    orders ||--o{ payments : ""
    orders ||--o{ reviews : ""
    stores ||--o{ reviews : ""
    products ||--o{ reviews : ""

    users ||--o{ favorites : ""
    stores ||--o{ favorites : ""
    users ||--o{ notifications : ""
    users ||--o{ support_tickets : ""
    users ||--o{ activity_logs : ""
    stores ||--o{ announcements : "promotes"

    users {
        uuid id PK
        uuid role_id FK
        string email UK
        string university_id UK "student / staff ID"
        string user_type "student|lecturer|staff"
        string status "active|suspended"
        string fcm_token
    }
    stores {
        uuid id PK
        uuid owner_id FK
        uuid building_id FK
        string slug UK
        time opening_time
        time closing_time
        string status "active|suspended"
        bool is_open
        decimal rating_avg
    }
    products {
        uuid id PK
        uuid store_id FK
        uuid category_id FK
        decimal price "CHECK >= 0"
        int stock_quantity "NULL = untracked, CHECK >= 0"
        bool is_available
        int sold_count
    }
    orders {
        uuid id PK
        string order_number UK
        uuid customer_id FK
        uuid store_id FK
        string payment_method "cash_on_pickup|khqr|card"
        string payment_status "unpaid|pending|paid|refund_pending|refunded"
        string status
        decimal subtotal
        decimal total
        string pickup_code
        string idempotency_key "UK with customer_id"
    }
    payments {
        uuid id PK
        uuid order_id FK
        string method
        string provider "cash|payway|test"
        decimal amount
        string status "pending|paid|failed|cancelled|refund_pending|refunded"
        string provider_reference "UK with provider (PayWay tran_id)"
        timestamp expires_at
        timestamp checked_at
    }
```

## Key constraints & indexes

| Table | Constraint / index | Why |
|---|---|---|
| `orders` | `UNIQUE(customer_id, idempotency_key)` | Duplicate submissions (double tap, retry) return the same order |
| `orders` | `CHECK amounts >= 0` | Data integrity |
| `orders` | indexes on `(store_id,status)`, `(customer_id,created_at)`, `status`, `created_at` | Order boards, history, reports |
| `products` | `CHECK price >= 0`, `CHECK stock_quantity >= 0` | Stock can never go negative even under race conditions |
| `reviews` | partial unique indexes (store review / product review per order), `CHECK rating 1–5` | One review per order |
| `favorites`, `store_staff`, `cart_items` | composite unique keys | No duplicates |
| `payments` | `UNIQUE(provider, provider_reference)` | A PayWay transaction can only pay one order |

## Order state machine

```mermaid
stateDiagram-v2
    [*] --> pending : customer places order (cash)
    [*] --> awaiting_payment : customer places order (KHQR / card)
    awaiting_payment --> pending : PayWay confirms payment
    awaiting_payment --> cancelled : customer cancels / unpaid after 30 min
    pending --> accepted : store accepts
    pending --> rejected : store rejects
    pending --> cancelled : customer cancels
    accepted --> preparing
    preparing --> ready
    accepted --> cancelled : store / admin
    preparing --> cancelled : store / admin
    ready --> picked_up : store verifies 4-digit code
    ready --> cancelled : store / admin
    picked_up --> [*]
```

Side effects handled in one DB transaction by `OrderWorkflowService`: timestamps, stock return on
cancel/reject, payment status (cash is marked **paid only when handed over**; a paid KHQR/card order that is
cancelled or rejected becomes `refund_pending` until an admin marks it refunded), `sold_count`,
status log, then notifications + broadcast event after commit.
