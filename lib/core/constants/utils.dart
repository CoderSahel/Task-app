import 'package:flutter/material.dart';

Color strengthenColor(Color color, double factor) {
  double scale(double channel) => (channel * factor).clamp(0.0, 1.0);
  return Color.from(
    alpha: color.a,
    red: scale(color.r),
    green: scale(color.g),
    blue: scale(color.b),
  );
}

List<DateTime> generateWeekDates(int weekOffset) {
  final today = DateTime.now();
  final monday = today.day - (today.weekday - 1) + weekOffset * 7;

  // Building each date from its day number stays correct when clocks change.
  return List.generate(
    7,
    (index) => DateTime(today.year, today.month, monday + index),
  );
}

/// Six hex digits, without the alpha channel.
String rgbToHex(Color color) {
  return color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2);
}

Color hexToRgb(String hex) {
  return Color(int.parse(hex, radix: 16) + 0xFF000000);
}
