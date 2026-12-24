<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Building;
use App\Models\Store;
use App\Models\SystemSetting;
use App\Support\Media;
use Illuminate\Http\JsonResponse;

/**
 * RUPP Campus I map data (coordinates are WGS84, the same as Google Maps).
 * Building positions/footprints come from OpenStreetMap (ODbL).
 */
class MapController extends Controller
{
    /** GET /api/campus/map — campus outline, buildings and store pins. */
    public function campus(): JsonResponse
    {
        $buildings = Building::where('is_active', true)
            ->whereNotNull('latitude')
            ->with('faculty')
            ->orderBy('name')
            ->get();

        $stores = Store::active()->with('building')->get()
            ->map(fn (Store $s) => ($c = $s->coordinates()) ? [
                'id' => $s->id,
                'name' => $s->name,
                'latitude' => $c['lat'],
                'longitude' => $c['lng'],
                'building' => $s->building?->name,
                'location_note' => $s->location_note,
                'logo_url' => Media::url($s->logo_path),
                'is_open_now' => $s->isAcceptingOrders(),
                'rating_avg' => round((float) $s->rating_avg, 1),
            ] : null)
            ->filter()->values();

        return $this->ok([
            'campus' => SystemSetting::get('campus_map'),
            'buildings' => $buildings->map(fn (Building $b) => [
                'id' => $b->id,
                'code' => $b->code,
                'name' => $b->name,
                'official_map_no' => $b->official_map_no,
                'zone' => $b->faculty?->name,
                'zone_id' => $b->faculty_id,
                'latitude' => $b->latitude,
                'longitude' => $b->longitude,
                'polygon' => $b->polygon,
            ])->values(),
            'stores' => $stores,
        ]);
    }
}
