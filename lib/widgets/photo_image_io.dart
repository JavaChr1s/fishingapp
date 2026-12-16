import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../services/storage_file_io.dart' as files;

Widget buildPhoto(String path, {BoxFit fit = BoxFit.cover, double? width, double? height}) {
  Widget image(String file) => Image.file(
        File(file),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, _, _) =>
            const ColoredBox(color: Colors.black12, child: Center(child: Icon(Icons.broken_image_rounded))),
      );
  final resolved = files.photoFilePathSync(path);
  if (resolved != null) return image(resolved);
  // App-Ordner noch nicht bekannt (sehr früh nach dem Start): kurz nachladen.
  return FutureBuilder<String>(
    future: files.photoFilePath(path),
    builder: (_, snap) => snap.hasData ? image(snap.data!) : SizedBox(width: width, height: height),
  );
}
