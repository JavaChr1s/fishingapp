import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_info.dart';
import '../core/theme.dart';
import '../models/pond.dart';
import '../services/location_service.dart';
import '../services/pond_service.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'paywall_screen.dart';

/// Forellenhöfe und Angelteiche in der Nähe, mit Google-Bewertungen,
/// Filter nach Sternen und Entfernung sowie Routenplaner.
class PondsScreen extends ConsumerWidget {
  const PondsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PondsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forellenhöfe')),
      body: const PondsView(),
    );
  }
}

class PondsView extends ConsumerStatefulWidget {
  const PondsView({super.key});

  @override
  ConsumerState<PondsView> createState() => _PondsViewState();
}

class _PondsViewState extends ConsumerState<PondsView> {
  static const radii = [5.0, 10.0, 25.0, 50.0];
  static const stars = [0.0, 3.5, 4.0, 4.5];

  double _radiusKm = 25;
  double _minStars = 0;
  PondSort _sort = PondSort.distance;
  GeoPoint? _origin;
  GeoPoint? _cameraCenter;
  bool _cameraMoved = false;
  bool _loading = false;
  String? _error;
  PondSearchResult? _result;
  gm.GoogleMapController? _map;

  bool get _showMap => AppInfo.googleMapsEnabled && !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final LocationResult? loc = ref.read(locationProvider).value;
    final GeoPoint p = loc?.point ?? ref.read(effectivePointProvider);
    _origin = p;
    await _search(p);
  }

  Future<void> _search(GeoPoint center, {double? radiusKm}) async {
    final r = radiusKm ?? _radiusKm;
    setState(() {
      _loading = true;
      _error = null;
      _cameraMoved = false;
    });
    try {
      final res = await ref
          .read(pondServiceProvider)
          .search(center.latitude, center.longitude, radiusKm: r, ratings: ref.read(isProProvider));
      if (!mounted) return;
      setState(() => _result = res);
    } on PondException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setRadius(double r) {
    setState(() => _radiusKm = r);
    final res = _result;
    // Größerer Radius braucht eine neue Suche, kleiner wird nur gefiltert.
    if (res == null || r > res.radiusKm) {
      _search(GeoPoint(res?.centerLat ?? _origin!.latitude, res?.centerLng ?? _origin!.longitude), radiusKm: r);
    }
    _map?.animateCamera(gm.CameraUpdate.newLatLngZoom(_centerLatLng, _zoomFor(r)));
  }

  gm.LatLng get _centerLatLng {
    final res = _result;
    if (res != null) return gm.LatLng(res.centerLat, res.centerLng);
    final GeoPoint o = _origin ?? ref.read(effectivePointProvider);
    return gm.LatLng(o.latitude, o.longitude);
  }

  static double _zoomFor(double km) => switch (km) {
        <= 5 => 12,
        <= 10 => 11,
        <= 25 => 9.6,
        _ => 8.6,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final res = _result;
    final ponds = res == null ? const <Pond>[] : filterPonds(res.ponds, minStars: _minStars, maxKm: _radiusKm, sort: _sort);
    final ratingsLive = res?.ratings == RatingStatus.live;
    final isPro = ref.watch(isProProvider);

    return RefreshIndicator(
      onRefresh: () => _search(GeoPoint(_centerLatLng.latitude, _centerLatLng.longitude)),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (_showMap) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 280,
                child: Stack(children: [
                  gm.GoogleMap(
                    initialCameraPosition: gm.CameraPosition(target: _centerLatLng, zoom: _zoomFor(_radiusKm)),
                    myLocationEnabled: ref.read(locationProvider).value != null,
                    myLocationButtonEnabled: true,
                    onMapCreated: (c) => _map = c,
                    onCameraMove: (pos) => _cameraCenter = GeoPoint(pos.target.latitude, pos.target.longitude),
                    onCameraIdle: () {
                      final c = _cameraCenter;
                      if (c == null || res == null) return;
                      final moved = haversineKm(c.latitude, c.longitude, res.centerLat, res.centerLng) > _radiusKm * 0.3;
                      if (moved != _cameraMoved) setState(() => _cameraMoved = moved);
                    },
                    markers: {
                      for (final p in ponds)
                        gm.Marker(
                          markerId: gm.MarkerId(p.id),
                          position: gm.LatLng(p.lat, p.lng),
                          infoWindow: gm.InfoWindow(
                            title: p.name,
                            snippet: p.hasRating ? '★ ${p.rating!.toStringAsFixed(1)} (${p.ratingCount}) · ${_km(p.distanceKm)}' : _km(p.distanceKm),
                            onTap: () => openPond(context, p, isPro: isPro),
                          ),
                        ),
                    },
                  ),
                  if (_cameraMoved)
                    Positioned(
                      top: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: FilledButton.icon(
                          onPressed: () => _search(_cameraCenter!),
                          icon: const Icon(Icons.search_rounded, size: 18),
                          label: const Text('In diesem Bereich suchen'),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _FilterRow(
            label: 'Umkreis',
            children: [
              for (final r in radii)
                ChoiceChip(label: Text('${r.round()} km'), selected: _radiusKm == r, onSelected: (_) => _setRadius(r)),
            ],
          ),
          _FilterRow(
            label: 'Sterne',
            children: [
              for (final s in stars)
                ChoiceChip(
                  avatar: s == 0 ? null : const Icon(Icons.star_rounded, size: 16, color: AppColors.sun),
                  label: Text(s == 0 ? 'Alle' : '${s.toStringAsFixed(1).replaceAll('.', ',')}+'),
                  selected: _minStars == s,
                  onSelected: (_) {
                    if (s > 0 && !isPro) {
                      PaywallScreen.open(context, highlight: ProFeature.ponds);
                    } else if (s == 0 || ratingsLive) {
                      setState(() => _minStars = s);
                    }
                  },
                ),
            ],
          ),
          _FilterRow(
            label: 'Sortieren',
            children: [
              ChoiceChip(label: const Text('Nächste'), selected: _sort == PondSort.distance, onSelected: (_) => setState(() => _sort = PondSort.distance)),
              ChoiceChip(
                label: const Text('Beste Bewertung'),
                selected: _sort == PondSort.rating,
                onSelected: (_) {
                  if (!isPro) {
                    PaywallScreen.open(context, highlight: ProFeature.ponds);
                  } else if (ratingsLive) {
                    setState(() => _sort = PondSort.rating);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            _Banner(icon: Icons.cloud_off_rounded, color: AppColors.danger, text: _error!)
          else if (isPro && res?.ratings.message != null)
            _Banner(icon: Icons.info_outline_rounded, color: AppColors.caution, text: res!.ratings.message!)
          else if (!isPro && res != null)
            InkWell(
              onTap: () => PaywallScreen.open(context, highlight: ProFeature.ponds),
              child: const _Banner(
                icon: Icons.workspace_premium_rounded,
                color: AppColors.petrol,
                text: 'Mit Pro siehst du die Google-Sterne direkt hier und kannst nach Bewertung filtern. '
                    'Ohne Pro öffnet ein Tipp den Teich in Google Maps.',
              ),
            ),
          if (res != null && !_loading) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Text(
                ponds.isEmpty
                    ? (res.ponds.isEmpty && res.osmFailed
                        ? 'Die Teichliste ist gerade nicht erreichbar. Bitte versuche es in ein paar Minuten noch einmal.'
                        : res.ponds.isEmpty
                            ? 'Keine Teiche im Umkreis gefunden. Vergrößere den Umkreis.'
                            : 'Kein Teich passt zum Filter. Vergrößere den Umkreis oder senke die Sterne.')
                    : '${ponds.length} ${ponds.length == 1 ? 'Teich' : 'Teiche'} im Umkreis von ${_radiusKm.round()} km',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            for (final p in ponds) PondTile(pond: p, isPro: isPro),
          ],
          const SizedBox(height: 12),
          Text(
            'Teiche: © OpenStreetMap-Mitwirkende · Standorte${ratingsLive ? ' und Bewertungen' : ''}: Google. '
            'Angaben ohne Gewähr, bitte Öffnungszeiten und Preise beim Betreiber prüfen.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

String _km(double km) => km < 10 ? '${km.toStringAsFixed(1).replaceAll('.', ',')} km' : '${km.round()} km';

class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: children),
      ]),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SectionCard(
        color: color.withValues(alpha: 0.12),
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ]),
      ),
    );
  }
}

/// Sternanzeige mit halben Sternen.
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.rating, this.size = 16});
  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          rating >= i
              ? Icons.star_rounded
              : rating >= i - 0.5
                  ? Icons.star_half_rounded
                  : Icons.star_outline_rounded,
          size: size,
          color: AppColors.sun,
        ),
    ]);
  }
}

class PondTile extends StatelessWidget {
  const PondTile({super.key, required this.pond, this.isPro = true});
  final Pond pond;
  final bool isPro;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = pond;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        onTap: () => openPond(context, p, isPro: isPro),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: AppColors.teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
            alignment: Alignment.center,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.near_me_rounded, size: 16, color: AppColors.teal),
              Text(_km(p.distanceKm), style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.hasName ? p.name : 'Angelteich (Name in Google Maps)', maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              if (p.hasRating)
                Row(children: [
                  Text(p.rating!.toStringAsFixed(1).replaceAll('.', ','), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 4),
                  StarRating(rating: p.rating!),
                  const SizedBox(width: 4),
                  Flexible(child: Text('(${p.ratingCount})', style: theme.textTheme.bodySmall)),
                ])
              else
                Text(
                  isPro ? 'Keine Google-Bewertung' : 'Bewertungen in Google Maps',
                  style: theme.textTheme.bodySmall?.copyWith(color: isPro ? null : AppColors.petrol),
                ),
              if (p.address != null) Text(p.address!, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
            ]),
          ),
          IconButton(
            tooltip: 'Route planen',
            icon: const Icon(Icons.directions_rounded, color: AppColors.petrol),
            onPressed: () => showRouteOptions(context, p),
          ),
        ]),
      ),
    );
  }
}

/// Pro: Details in der App. Sonst nach Bestätigung zu Google Maps.
Future<void> openPond(BuildContext context, Pond p, {required bool isPro}) async {
  if (isPro) return showPondSheet(context, p);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(p.hasName ? p.name : 'Angelteich'),
      content: const Text('Bewertungen, Fotos und Öffnungszeiten siehst du in Google Maps. Jetzt Google Maps öffnen?'),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(ctx, false);
            PaywallScreen.open(context, highlight: ProFeature.ponds);
          },
          child: const Text('Pro: direkt hier'),
        ),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Google Maps öffnen')),
      ],
    ),
  );
  if (ok == true) await launchUrl(googleMapsPlaceUri(p), mode: LaunchMode.externalApplication);
}

Future<void> showPondSheet(BuildContext context, Pond p) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.hasName ? p.name : 'Angelteich', style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            if (p.hasRating)
              Row(children: [
                StarRating(rating: p.rating!, size: 20),
                const SizedBox(width: 6),
                Text('${p.rating!.toStringAsFixed(1).replaceAll('.', ',')} · ${p.ratingCount} Bewertungen auf Google'),
              ]),
            const SizedBox(height: 8),
            _Info(Icons.near_me_rounded, '${_km(p.distanceKm)} entfernt (Luftlinie)'),
            if (p.address != null) _Info(Icons.place_rounded, p.address!),
            if (p.openingHours != null) _Info(Icons.schedule_rounded, p.openingHours!),
            if (p.phone != null) _Info(Icons.phone_rounded, p.phone!, onTap: () => launchUrl(Uri(scheme: 'tel', path: p.phone!.replaceAll(' ', '')))),
            if (p.website != null) _Info(Icons.language_rounded, p.website!, onTap: () => launchUrl(Uri.parse(p.website!), mode: LaunchMode.externalApplication)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showRouteOptions(ctx, p),
                  icon: const Icon(Icons.directions_rounded),
                  label: const Text('Route'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => launchUrl(googleMapsPlaceUri(p), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.reviews_rounded),
                  label: const Text('Bewertungen'),
                ),
              ),
            ]),
          ]),
        ),
      );
    },
  );
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.text, {this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ]),
        ),
      );
}

/// Link zur Google-Maps-Seite des Teichs (zeigt dort alle Bewertungen).
Uri googleMapsPlaceUri(Pond p) {
  if (p.mapsUri != null) return Uri.parse(p.mapsUri!);
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': p.placeId == null || !p.hasName ? '${p.name} ${p.lat},${p.lng}' : p.name,
    if (p.placeId != null) 'query_place_id': p.placeId!,
  });
}

Uri googleRouteUri(Pond p) => Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${p.lat},${p.lng}',
      if (p.placeId != null) 'destination_place_id': p.placeId!,
      'travelmode': 'driving',
    });

Uri appleRouteUri(Pond p) => Uri.https('maps.apple.com', '/', {'daddr': '${p.lat},${p.lng}', 'dirflg': 'd', 'q': p.name});

Future<void> showRouteOptions(BuildContext context, Pond p) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text('Route zu ${p.name}', style: Theme.of(ctx).textTheme.titleMedium)),
        if (defaultTargetPlatform == TargetPlatform.iOS || kIsWeb)
          ListTile(
            leading: const Icon(Icons.map_rounded),
            title: const Text('Apple Karten'),
            onTap: () {
              Navigator.pop(ctx);
              unawaited(launchUrl(appleRouteUri(p), mode: LaunchMode.externalApplication));
            },
          ),
        ListTile(
          leading: const Icon(Icons.directions_car_rounded),
          title: const Text('Google Maps'),
          onTap: () {
            Navigator.pop(ctx);
            unawaited(launchUrl(googleRouteUri(p), mode: LaunchMode.externalApplication));
          },
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

