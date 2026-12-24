<?php

namespace App\Http\Controllers\Api\Admin;

use App\Enums\RoleName;
use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\Role;
use App\Models\User;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;

/** User and role management. */
class AdminUserController extends Controller
{
    /** GET /api/admin/users?search=&role=&status=&user_type= */
    public function index(Request $request): JsonResponse
    {
        $users = User::with('role')
            ->when($request->search, fn ($q, $s) => $q->where(fn ($w) => $w
                ->where('name', 'ilike', "%$s%")->orWhere('email', 'ilike', "%$s%")
                ->orWhere('university_id', 'ilike', "%$s%")->orWhere('phone', 'ilike', "%$s%")))
            ->when($request->role, fn ($q, $r) => $q->whereHas('role', fn ($w) => $w->where('name', $r)))
            ->when($request->status, fn ($q, $s) => $q->where('status', $s))
            ->when($request->user_type, fn ($q, $t) => $q->where('user_type', $t))
            ->latest()
            ->paginate($this->perPage(20));

        return $this->ok(UserResource::collection($users));
    }

    public function roles(): JsonResponse
    {
        return $this->ok(Role::orderBy('name')->get(['id', 'name', 'display_name', 'description']));
    }

    public function show(User $user): JsonResponse
    {
        return $this->ok(new UserResource($user->load('role')));
    }

    /** POST /api/admin/users — create any account (customer, store owner, admin). */
    public function store(Request $request): JsonResponse
    {
        $data = $this->validated($request);

        $user = User::create([
            'role_id' => Role::idFor($data['role']),
            'name' => $data['name'],
            'email' => strtolower($data['email']),
            'university_id' => isset($data['university_id']) ? strtoupper($data['university_id']) : null,
            'user_type' => $data['role'] === 'customer' ? ($data['user_type'] ?? 'student') : null,
            'phone' => $data['phone'] ?? null,
            'password' => $data['password'],
            'status' => $data['status'] ?? 'active',
        ]);

        ActivityLogger::log('user.created', "Admin created {$data['role']} account {$user->email}", $user);

        return $this->created(new UserResource($user->load('role')), 'Account created.');
    }

    /** PUT /api/admin/users/{id} — edit info and/or assign a role. */
    public function update(Request $request, User $user): JsonResponse
    {
        $data = $this->validated($request, $user);

        if (isset($data['role']) && $user->id === $request->user()->id && $data['role'] !== 'admin') {
            throw ValidationException::withMessages(['role' => 'You cannot remove your own admin role.']);
        }

        $fields = collect($data)->only(['name', 'email', 'university_id', 'user_type', 'phone', 'status'])->all();
        if (! empty($data['password'])) {
            $fields['password'] = $data['password'];
        }
        if (isset($data['role'])) {
            $fields['role_id'] = Role::idFor($data['role']);
        }
        $user->update($fields);

        ActivityLogger::log('user.updated', "Admin updated {$user->email}", $user, array_keys($data));

        return $this->ok(new UserResource($user->fresh('role')), 'User updated.');
    }

    /** PATCH /api/admin/users/{id}/status {status: active|suspended} */
    public function updateStatus(Request $request, User $user): JsonResponse
    {
        $request->validate(['status' => ['required', 'in:active,suspended']]);
        if ($user->id === $request->user()->id) {
            throw ValidationException::withMessages(['status' => 'You cannot suspend your own account.']);
        }

        $user->update(['status' => $request->status]);
        if ($request->status === 'suspended') {
            $user->tokens()->delete(); // sign out everywhere
        }
        ActivityLogger::log('user.'.$request->status, "{$user->email} {$request->status}", $user);

        return $this->ok(new UserResource($user->load('role')), $request->status === 'active' ? 'Account activated.' : 'Account suspended.');
    }

    private function validated(Request $request, ?User $user = null): array
    {
        $req = $user ? 'sometimes' : 'required';

        return $request->validate([
            'name' => [$req, 'string', 'max:100'],
            'email' => [$req, 'email:rfc', 'max:150', Rule::unique('users', 'email')->ignore($user?->id)],
            'university_id' => ['nullable', 'string', 'max:50', Rule::unique('users', 'university_id')->ignore($user?->id)],
            'user_type' => ['nullable', 'in:student,lecturer,staff'],
            'phone' => ['nullable', 'string', 'regex:/^\+?[0-9 ]{8,15}$/'],
            'role' => [$req, Rule::in(array_map(fn ($r) => $r->value, RoleName::cases()))],
            'status' => ['sometimes', 'in:active,suspended'],
            'password' => [$user ? 'nullable' : 'required', Password::min(8)->letters()->numbers()],
        ]);
    }
}
