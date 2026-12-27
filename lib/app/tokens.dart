import 'package:material_ui/material_ui.dart';

/// Colours, spacing and type for ADVIO. Ink is for the app's own frame (dock, menu, balance card),
/// white is for the person's records, and lime marks the one thing to do or where you are.
abstract final class Palette {
  static const paper = Color(0xFFF2F4ED);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF191B17);
  static const graphite = Color(0xFF555A50);
  static const mute = Color(0xFF686D63);
  static const line = Color(0xFFE1E4DA);

  /// Edges of things you can type in or press, which need to be seen more than a divider.
  static const edge = Color(0xFFC9CDC0);

  /// The groove behind a switch.
  static const well = Color(0xFFE5E8DC);
  static const lime = Color(0xFFD4F53C);
  static const limeSoft = Color(0xFFECF9B8);

  /// Text you can press. A lime dark enough to read on white.
  static const link = Color(0xFF4C6100);

  static const clay = Color(0xFFB83A22);
  static const moss = Color(0xFF2B7443);
  static const amber = Color(0xFF875C00);
  static const slate = Color(0xFF345C85);
  static const olive = Color(0xFF5B7200);
}

/// The white rounded surface every card, tile and list item sits on.
abstract final class Decor {
  static const radius = 20.0;
  static BoxDecoration card({Color color = Palette.surface}) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: Palette.line),
  );
}

/// How long things move for. Everything that moves uses these, so the app feels like one piece.
abstract final class Motion {
  static const quick = Duration(milliseconds: 140);
  static const normal = Duration(milliseconds: 240);
  static const curve = Curves.easeOutCubic;

  /// True when the person has asked their phone to reduce motion.
  static bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);
}

abstract final class Gap {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 40.0;

  /// The margin down each side of a page.
  static const page = 20.0;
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
    // It has one weight; asking for another makes a smeared fake bold.
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    color: Palette.ink,
  );
  static const heading = TextStyle(
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: Palette.ink,
  );
  static const body = TextStyle(fontSize: 15, height: 1.45, letterSpacing: 0, color: Palette.ink);
  static const small = TextStyle(
    fontSize: 13,
    height: 1.4,
    letterSpacing: 0,
    color: Palette.graphite,
  );
  static const micro = TextStyle(fontSize: 12, height: 1.35, letterSpacing: 0, color: Palette.mute);
  static const figure = TextStyle(
    fontSize: 15,
    height: 1.4,
    letterSpacing: 0,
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
