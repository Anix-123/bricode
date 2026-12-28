import 'package:material_ui/material_ui.dart';

class AppColors {
  static const paper = Color(0xFFF5F0E6);
  static const paper2 = Color(0xFFEDE6D8);
  static const card = Color(0xFFFFFDF8);
  static const ink = Color(0xFF18231F);
  static const inkSoft = Color(0xFF35443D);
  static const muted = Color(0xFF68736C);
  static const line = Color(0xFFE1D8C8);
  static const lineStrong = Color(0xFFCFC3AF);
  static const orange = Color(0xFFFF6B35);
  static const orangeStrong = Color(0xFFE8551F);
  static const orangeSoft = Color(0xFFFFE1D1);
  static const orangeInk = Color(0xFF8A3310);
  static const teal = Color(0xFF1D9A8A);
  static const tealSoft = Color(0xFFD9F1EB);
  static const tealInk = Color(0xFF0D6256);
  static const yellow = Color(0xFFF4B942);
  static const blue = Color(0xFF3F63C8);
  static const plum = Color(0xFF8A4BBD);
  static const danger = Color(0xFFC53A32);
  static const codeBg = Color(0xFF111A17);
  static const codeBg2 = Color(0xFF18241F);

  static Color accent(String name) {
    switch (name) {
      case 'teal':
        return teal;
      case 'blue':
        return blue;
      case 'plum':
        return plum;
      case 'yellow':
        return yellow;
      case 'orange':
      default:
        return orange;
    }
  }

  static Color accentSoft(String name) {
    switch (name) {
      case 'teal':
        return tealSoft;
      case 'blue':
        return const Color(0xFFE0E8FB);
      case 'plum':
        return const Color(0xFFEFE2F8);
      case 'yellow':
        return const Color(0xFFFDEFD0);
      case 'orange':
      default:
        return orangeSoft;
    }
  }

  static Color accentInk(String name) {
    switch (name) {
      case 'teal':
        return tealInk;
      case 'blue':
        return const Color(0xFF24408C);
      case 'plum':
        return const Color(0xFF5C2D82);
      case 'yellow':
        return const Color(0xFF7A560B);
      case 'orange':
      default:
        return orangeInk;
    }
  }
}

const TextStyle kDisplay = TextStyle(
  fontFamily: 'BricolageGrotesque',
  fontWeight: FontWeight.w800,
  color: AppColors.ink,
  height: 1.08,
  letterSpacing: -0.5,
);

const TextStyle kBody = TextStyle(
  fontFamily: 'DMSans',
  fontWeight: FontWeight.w400,
  color: AppColors.inkSoft,
  height: 1.5,
  fontSize: 15,
);

const TextStyle kMono = TextStyle(
  fontFamily: 'JetBrainsMono',
  fontWeight: FontWeight.w400,
  color: AppColors.ink,
  fontSize: 13.5,
  height: 1.6,
);

ThemeData buildBricodeTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.orange, brightness: Brightness.light).copyWith(
    primary: AppColors.orange,
    onPrimary: AppColors.ink,
    secondary: AppColors.teal,
    onSecondary: Colors.white,
    surface: AppColors.card,
    onSurface: AppColors.ink,
    error: AppColors.danger,
    outline: AppColors.lineStrong,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.paper,
    fontFamily: 'DMSans',
    splashFactory: InkSparkle.splashFactory,
  );

  final textTheme = base.textTheme
      .apply(fontFamily: 'DMSans', bodyColor: AppColors.ink, displayColor: AppColors.ink)
      .copyWith(
        displayLarge: kDisplay.copyWith(fontSize: 40),
        displayMedium: kDisplay.copyWith(fontSize: 34),
        displaySmall: kDisplay.copyWith(fontSize: 28),
        headlineLarge: kDisplay.copyWith(fontSize: 26),
        headlineMedium: kDisplay.copyWith(fontSize: 23),
        headlineSmall: kDisplay.copyWith(fontSize: 20),
        titleLarge: kDisplay.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        titleMedium: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.ink),
        titleSmall: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink),
        bodyLarge: kBody.copyWith(fontSize: 16),
        bodyMedium: kBody,
        bodySmall: kBody.copyWith(fontSize: 13, color: AppColors.muted),
        labelLarge: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.ink),
        labelMedium: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.inkSoft),
        labelSmall: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w500, fontSize: 12, color: AppColors.muted),
      );

  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

  return base.copyWith(
    textTheme: textTheme,
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: AppColors.line,
        disabledForegroundColor: AppColors.muted,
        elevation: 0,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: buttonShape,
        textStyle: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 0),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.card,
        side: const BorderSide(color: AppColors.lineStrong, width: 1.2),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        shape: buttonShape,
        textStyle: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 0),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.orangeInk,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        textStyle: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AppColors.ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: AppColors.orange,
      inactiveTrackColor: AppColors.paper2,
      thumbColor: AppColors.orange,
      overlayColor: AppColors.orange.withValues(alpha: 0.15),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      trackShape: const RoundedRectSliderTrackShape(),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: AppColors.orangeSoft,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'DMSans',
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
          color: selected ? AppColors.ink : AppColors.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(color: selected ? AppColors.orangeStrong : AppColors.muted, size: 24);
      }),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: kDisplay.copyWith(fontSize: 21),
      contentTextStyle: kBody,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(fontFamily: 'DMSans', color: AppColors.paper, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.orange,
      selectionColor: Color(0x47FF6B35),
      selectionHandleColor: AppColors.orange,
    ),
  );
}

// -----------------------------------------------------------------------------
// Petits composants d'interface partagés
// -----------------------------------------------------------------------------

class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = AppColors.card,
    this.borderColor = AppColors.line,
    this.radius = 22,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final decorated = Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: const [
          BoxShadow(color: Color(0x14232B27), blurRadius: 22, offset: Offset(0, 10)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return decorated;
  }
}

class EyebrowText extends StatelessWidget {
  const EyebrowText(this.text, {super.key, this.color = AppColors.muted});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontFamily: 'DMSans',
        fontWeight: FontWeight.w700,
        fontSize: 11.5,
        letterSpacing: 1.1,
        color: color,
      ),
    );
  }
}

class PillTag extends StatelessWidget {
  const PillTag({
    super.key,
    required this.label,
    this.background = AppColors.paper2,
    this.foreground = AppColors.inkSoft,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12, color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class MiniProgressBar extends StatelessWidget {
  const MiniProgressBar({super.key, required this.value, this.color = AppColors.orange, this.height = 7});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: height,
        color: AppColors.paper2,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: clamped,
          child: Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.eyebrow, required this.title, this.trailing});

  final String eyebrow;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EyebrowText(eyebrow, color: AppColors.orangeInk),
              const SizedBox(height: 6),
              Text(title, style: kDisplay.copyWith(fontSize: 23)),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
