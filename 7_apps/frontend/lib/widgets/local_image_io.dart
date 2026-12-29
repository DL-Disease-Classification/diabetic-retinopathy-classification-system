import 'dart:io';

import 'package:flutter/widgets.dart';

/// Phone: the photo lives on the phone that took it, so on another
/// device (or after reinstalling) the file may be missing.
ImageProvider? localImage(String? path) {
  if (path == null) return null;
  final f = File(path);
  return f.existsSync() ? FileImage(f) : null;
}
