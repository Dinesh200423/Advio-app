import 'package:material_ui/material_ui.dart';

/// Colours, spacing and type for ADVIO. The lime is the brand colour and is kept for
/// the one primary action on a screen and for the active marker in navigation.
abstract final class Palette {
  static const paper = Color(0xFFF3F4F0);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF1C1C1C);
  static const graphite = Color(0xFF5E5E5E);
  static const mute = Color(0xFF8A8F94);
  static const line = Color(0xFFD6D6D6);
  static const lime = Color(0xFFD4F53C);

  static const clay = Color(0xFFB5482F);
  static const moss = Color(0xFF3F7A4D);
  static const amber = Color(0xFF9A6B00);
  static const slate = Color(0xFF44627A);
  static const olive = Color(0xFF6F8A00);
}

/// The white rounded surface every card, tile and list item sits on.
abstract final class Decor {
  static BoxDecoration card({Color color = Palette.surface}) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: Palette.line),
    boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 8, offset: Offset(0, 2))],
  );
}

abstract final class Gap {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 40.0;
}

abstract final class Type {
  static const _tabular = [FontFeature.tabularFigures()];

  static const display = TextStyle(
    fontSize: 30,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    color: Palette.ink,
  );

  /// Page titles use Krona One, the wide face from the ADVIO website. It runs wide, so it stays small.
  static const title = TextStyle(
    fontFamily: 'KronaOne',
    fontSize: 20,
    height: 1.3,
    color: Palette.ink,
  );
  static const heading = TextStyle(
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: Palette.ink,
  );
  static const body = TextStyle(fontSize: 15, height: 1.5, color: Palette.ink);
  static const small = TextStyle(fontSize: 13, height: 1.4, color: Palette.graphite);
  static const micro = TextStyle(fontSize: 12, height: 1.35, color: Palette.mute);
  static const figure = TextStyle(
    fontSize: 15,
    height: 1.4,
    fontWeight: FontWeight.w600,
    color: Palette.ink,
    fontFeatures: _tabular,
  );
  static const bigFigure = TextStyle(
    fontSize: 26,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    color: Palette.ink,
    fontFeatures: _tabular,
  );
}
