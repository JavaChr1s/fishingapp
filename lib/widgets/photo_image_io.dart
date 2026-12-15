import 'dart:io';

import 'package:material_ui/material_ui.dart';

Widget buildPhoto(String path, {BoxFit fit = BoxFit.cover, double? width, double? height}) => Image.file(
      File(path),
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black12, child: Center(child: Icon(Icons.broken_image_rounded))),
    );
