import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/maps/campus_map_data.dart';
import '../../../core/maps/campus_map_view.dart';
import '../../../core/theme/app_theme.dart';
import '../models/order.dart';

/// Small map on the order screen showing where to collect the food.
class PickupMap extends StatefulWidget {
  const PickupMap({super.key, required this.order});
  final Order order;

  @override
  State<PickupMap> createState() => _PickupMapState();
}

class _PickupMapState extends State<PickupMap> {
  late final Future<CampusMap> _campus = context.read<CampusMapRepository>().load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CampusMap>(
      future: _campus,
      builder: (context, snap) {
        if (snap.hasError) return const SizedBox.shrink();
        if (!snap.hasData) return const SizedBox(height: 220, child: Card(child: Center(child: CircularProgressIndicator())));
        final campus = snap.data!;
        final store = campus.stores.where((s) => s.id == widget.order.storeId).firstOrNull;
        if (store == null) return const SizedBox.shrink();

        return Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            SizedBox(
              height: 230,
              child: CampusMapView(
                campus: campus,
                pins: [CampusPin(id: store.id, position: store.position, title: store.name, subtitle: widget.order.storeLocation)],
                compact: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(children: [
                const Icon(Icons.map_outlined, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ['Pick up at ${store.name}', widget.order.storeLocation ?? ''].where((s) => s.isNotEmpty).join(' · '),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}
