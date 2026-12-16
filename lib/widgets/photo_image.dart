import 'package:material_ui/material_ui.dart';

import 'photo_image_stub.dart' if (dart.library.io) 'photo_image_io.dart' as impl;

/// Zeigt ein lokal gespeichertes Foto (iOS/Android: Datei, Web-Vorschau: Blob-URL).
class PhotoImage extends StatelessWidget {
  const PhotoImage(this.path, {super.key, this.fit = BoxFit.cover, this.width, this.height});
  final String path;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => impl.buildPhoto(path, fit: fit, width: width, height: height);
}
