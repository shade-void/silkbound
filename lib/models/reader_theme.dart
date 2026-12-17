import 'package:flutter/material.dart';

/// How the page itself is tinted while reading.
///
/// Implemented as a colour matrix over the rendered page rather than anything
/// pdfrx-specific, so it works on any PDF — scanned, digital, or image-only.
enum ReaderTheme { paper, mono, dim, ink }

extension ReaderThemeInfo on ReaderTheme {
  String get label => switch (this) {
        ReaderTheme.paper => 'Paper',
        ReaderTheme.mono => 'Black & white',
        ReaderTheme.dim => 'Dim',
        ReaderTheme.ink => 'Ink',
      };

  String get description => switch (this) {
        ReaderTheme.paper => 'The page as printed',
        ReaderTheme.mono => 'Black page, white text, no greys',
        ReaderTheme.dim => 'Softened for low light',
        ReaderTheme.ink => 'Inverted — light text on black',
      };

  IconData get icon => switch (this) {
        ReaderTheme.paper => Icons.description_outlined,
        ReaderTheme.mono => Icons.contrast,
        ReaderTheme.dim => Icons.brightness_medium_outlined,
        ReaderTheme.ink => Icons.dark_mode_outlined,
      };

  /// The colour pdfrx paints *behind* the page, chosen so that after the
  /// filter runs the surround ends up dark. Ink inverts, so it needs white
  /// going in to come out black.
  Color get surroundBeforeFilter =>
      (this == ReaderTheme.ink || this == ReaderTheme.mono)
          ? Colors.white
          : const Color(0xFF08090B);

  /// A small swatch for the picker, showing roughly what the page will become.
  Color get swatch => switch (this) {
        ReaderTheme.paper => const Color(0xFFFFFFFF),
        ReaderTheme.mono => const Color(0xFF000000),
        ReaderTheme.dim => const Color(0xFFB4B4B4),
        ReaderTheme.ink => const Color(0xFF101114),
      };

  /// [brightness] runs 0.45 to 1.0 and scales the result.
  ColorFilter filter(double brightness) {
    final b = brightness.clamp(0.45, 1.0);

    switch (this) {
      case ReaderTheme.paper:
        return _scale(b);

      case ReaderTheme.dim:
        return _scale(b * 0.74);

      case ReaderTheme.mono:
        // Greyscale, hard contrast, then invert. Unlike Ink — which is a
        // plain negative and leaves photographs looking like film negatives —
        // crushing the greys first means anything mid-tone lands on black or
        // white, so the result reads as a bitonal page rather than an image.
        return _invertedContrastGrey(3.2, b);

      case ReaderTheme.ink:
        // out = (255 - c) * b
        return ColorFilter.matrix(<double>[
          -b, 0, 0, 0, 255 * b, //
          0, -b, 0, 0, 255 * b, //
          0, 0, -b, 0, 255 * b, //
          0, 0, 0, 1, 0, //
        ]);
    }
  }

  static ColorFilter _scale(double b) => ColorFilter.matrix(<double>[
        b, 0, 0, 0, 0, //
        0, b, 0, 0, 0, //
        0, 0, b, 0, 0, //
        0, 0, 0, 1, 0, //
      ]);

  /// Luminance weights, per Rec. 709.
  static const double _lr = 0.2126;
  static const double _lg = 0.7152;
  static const double _lb = 0.0722;

  /// Greyscale, contrast pivoted on mid-grey, inverted, then brightness.
  ///
  ///   out = b * ( 255 - ( k * luminance + 127.5 * (1 - k) ) )
  ///       = -k*b * luminance  +  b * 127.5 * (1 + k)
  ///
  /// White paper (255) drives well below zero and clamps to black; black ink
  /// (0) drives past 255 and clamps to white.
  static ColorFilter _invertedContrastGrey(double k, double b) {
    final r = -_lr * k * b;
    final g = -_lg * k * b;
    final bl = -_lb * k * b;
    final offset = 127.5 * (1 + k) * b;

    return ColorFilter.matrix(<double>[
      r, g, bl, 0, offset, //
      r, g, bl, 0, offset, //
      r, g, bl, 0, offset, //
      0, 0, 0, 1, 0, //
    ]);
  }
}
