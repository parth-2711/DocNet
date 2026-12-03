import 'package:flutter/material.dart';

/// Architectural corner radius tokens — crisp and intentional rather than bubbly.
class AppRadius {
  AppRadius._();

  /// 8 px: Compact chips / inline tags
  static const double small = 8.0;

  /// 10 px: Inputs, buttons & small controls
  static const double input = 10.0;

  /// 14 px: Grouped panels & cards
  static const double large = 14.0;

  /// 18 px: Dialogs & bottom sheets
  static const double dialog = 18.0;

  /// Fully rounded pills
  static const double pill = 999.0;

  static const BorderRadius smallBorderRadius = BorderRadius.all(
    Radius.circular(small),
  );
  static const BorderRadius inputBorderRadius = BorderRadius.all(
    Radius.circular(input),
  );
  static const BorderRadius largeBorderRadius = BorderRadius.all(
    Radius.circular(large),
  );
  static const BorderRadius dialogBorderRadius = BorderRadius.all(
    Radius.circular(dialog),
  );
  static const BorderRadius pillBorderRadius = BorderRadius.all(
    Radius.circular(pill),
  );
}
