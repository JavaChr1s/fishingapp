import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/spot.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import 'catch_detail_screen.dart';
import 'spot_edit_screen.dart';

/// Private Fangkarte: Fänge und Gewässer. Daten verlassen nie das Gerät, nur Kartenkacheln werden geladen.
class CatchMapView extends ConsumerWidget {
  const CatchMapView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProGate(
      feature: ProFeature.map,
      height: double.infinity,
      preview: const CatchMapPreview(),
      child: const _Map(),
    );
  }
}

/// Karte mit Fängen (optional nur einer Art) und, ohne Artfilter, den Gewässern.
class CatchMap extends ConsumerWidget {
  const CatchMap({super.key, this.speciesId, this.interactive = true});

  /// Nur Fänge dieser Art, ohne Gewässer.
  final String? speciesId;
  final bool interactive;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Map(speciesId: speciesId, interactive: interactive);
}

class _Map extends ConsumerWidget {
  const _Map({this.speciesId, this.interactive = true});
  final String? speciesId;
  final bool interactive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catches = ref.watch(catchesProvider).where((c) => c.hasLocation && (speciesId == null || c.speciesId == speciesId)).toList();
    final spots = speciesId != null ? const <Spot>[] : ref.watch(spotsProvider).where((s) => s.hasLocation).toList();
    final center = ref.watch(effectivePointProvider);
    final points = [
      for (final c in catches) LatLng(c.latitude!, c.longitude!),
      for (final s in spots) LatLng(s.latitude!, s.longitude!),
    ];
    final options = points.length >= 2
        ? MapOptions(
            initialCameraFit: CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(60), maxZoom: 15),
            interactionOptions: InteractionOptions(flags: interactive ? InteractiveFlag.all : InteractiveFlag.none),
          )
        : MapOptions(
            initialCenter: points.isNotEmpty ? points.first : LatLng(center.latitude, center.longitude),
            initialZoom: points.isNotEmpty ? 13 : 9,
            interactionOptions: InteractionOptions(flags: interactive ? InteractiveFlag.all : InteractiveFlag.none),
          );

    return Stack(
      children: [
        FlutterMap(
          options: options,
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'de.kescher.kescher',
            ),
            MarkerLayer(
              markers: [
                for (final s in spots)
                  Marker(
                    point: LatLng(s.latitude!, s.longitude!),
                    width: 40,
                    height: 40,
                    child: GestureDetector(
                      onTap: () => SpotEditScreen.open(context, existing: s),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.petrol,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.water_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                  ),
                for (final c in catches)
                  Marker(
                    point: LatLng(c.latitude!, c.longitude!),
                    width: 46,
                    height: 46,
                    child: Tooltip(
                      message: '${findSpecies(c.speciesId)?.name ?? c.speciesId} · ${Fmt.cm(c.lengthCm)} · ${Fmt.date(c.time)}',
                      child: GestureDetector(
                        onTap: () => CatchDetailScreen.open(context, c.id),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.coral, width: 2.5),
                            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
                          ),
                          child: Center(child: FishIcon(speciesId: c.speciesId, size: 34)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SimpleAttributionLayer(builder: (_) => const Text('© OpenStreetMap-Mitwirkende')),
          ],
        ),
        if (points.isEmpty)
          Positioned(
            left: 16,
            right: 16,
            top: 16,
            child: SectionCard(
              child: Text(
                'Noch keine Fänge mit Standort. Erlaube beim Eintragen den Standort, dann erscheinen sie hier – nur für dich.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
      ],
    );
  }
}

/// Platzhalter-Karte für gesperrte Pro-Ansichten.
class CatchMapPreview extends StatelessWidget {
  const CatchMapPreview({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFFB9E3DC), Color(0xFFE8F1D8)]),
        ),
        child: Stack(
          children: [
            for (final (x, y) in [(0.2, 0.3), (0.6, 0.2), (0.45, 0.6), (0.75, 0.7), (0.3, 0.8)])
              Align(
                alignment: Alignment(x * 2 - 1, y * 2 - 1),
                child: const Icon(Icons.location_on_rounded, size: 36, color: AppColors.coral),
              ),
          ],
        ),
      );
}
