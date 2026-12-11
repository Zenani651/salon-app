import 'package:flutter/material.dart';

import '../models/service.dart';

extension CategoryStyle on ServiceCategory {
  IconData get icon => switch (this) {
        ServiceCategory.hair => Icons.content_cut,
        ServiceCategory.makeup => Icons.brush,
        ServiceCategory.nails => Icons.back_hand_outlined,
      };
}

String formatPrice(int priceZar) => 'R$priceZar';

String formatDuration(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}
