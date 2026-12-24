<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Building;
use App\Models\Faculty;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/** CRUD for campus locations: faculties → buildings (used by the campus map and store locations). */
class AdminCampusController extends Controller
{
    /** GET /api/admin/campus — full tree including inactive items. */
    public function tree(): JsonResponse
    {
        $faculties = Faculty::with('buildings')->withCount('buildings')->orderBy('name')->get();
        $unassigned = Building::whereNull('faculty_id')->orderBy('name')->get();

        return $this->ok(['faculties' => $faculties, 'unassigned_buildings' => $unassigned]);
    }

    // Faculties
    public function storeFaculty(Request $r): JsonResponse
    {
        $f = Faculty::create($r->validate([
            'name' => ['required', 'string', 'max:150', 'unique:faculties,name'],
            'code' => ['required', 'string', 'max:20', 'unique:faculties,code'],
            'description' => ['nullable', 'string', 'max:500'],
            'is_active' => ['sometimes', 'boolean'],
        ]));
        ActivityLogger::log('campus.faculty_created', "Faculty {$f->name} created", $f);

        return $this->created($f);
    }

    public function updateFaculty(Request $r, Faculty $faculty): JsonResponse
    {
        $faculty->update($r->validate([
            'name' => ['sometimes', 'string', 'max:150', Rule::unique('faculties', 'name')->ignore($faculty->id)],
            'code' => ['sometimes', 'string', 'max:20', Rule::unique('faculties', 'code')->ignore($faculty->id)],
            'description' => ['nullable', 'string', 'max:500'],
            'is_active' => ['sometimes', 'boolean'],
        ]));

        return $this->ok($faculty, 'Faculty updated.');
    }

    public function destroyFaculty(Faculty $faculty): JsonResponse
    {
        $faculty->delete();

        return $this->ok(null, 'Faculty deleted.');
    }

    // Buildings
    public function storeBuilding(Request $r): JsonResponse
    {
        $b = Building::create($r->validate([
            'faculty_id' => ['nullable', 'uuid', 'exists:faculties,id'],
            'name' => ['required', 'string', 'max:150'],
            'code' => ['required', 'string', 'max:20', 'unique:buildings,code'],
            'description' => ['nullable', 'string', 'max:255'],
            'latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'numeric', 'between:-180,180'],
            'is_active' => ['sometimes', 'boolean'],
        ]));
        ActivityLogger::log('campus.building_created', "Building {$b->name} created", $b);

        return $this->created($b);
    }

    public function updateBuilding(Request $r, Building $building): JsonResponse
    {
        $building->update($r->validate([
            'faculty_id' => ['nullable', 'uuid', 'exists:faculties,id'],
            'name' => ['sometimes', 'string', 'max:150'],
            'code' => ['sometimes', 'string', 'max:20', Rule::unique('buildings', 'code')->ignore($building->id)],
            'description' => ['nullable', 'string', 'max:255'],
            'latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'numeric', 'between:-180,180'],
            'is_active' => ['sometimes', 'boolean'],
        ]));

        return $this->ok($building, 'Building updated.');
    }

    public function destroyBuilding(Building $building): JsonResponse
    {
        $building->delete();

        return $this->ok(null, 'Building deleted.');
    }
}
