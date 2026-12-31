import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class Ui {
  static const gutter = 20.0;
  static const inset = 16.0;
  static const small = 12.0;
  static const card = 20.0;
  static const sheet = 28.0;
  static const button = Size(64, 52);
  static const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(small)),
  );
  static Duration motion(BuildContext context, [int ms = 200]) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: ms);
  static EdgeInsets page(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = ((width - 640) / 2).clamp(gutter, double.infinity);
    return EdgeInsets.fromLTRB(side, 8, side, 24);
  }
}

abstract final class AppTheme {
  static ThemeData build(ColorScheme colorScheme, {bool black = false}) {
    final isDark = colorScheme.brightness == Brightness.dark;
    final scheme = colorScheme.copyWith(
      surface: isDark ? const Color(0xFF1E1E1E) : Colors.white,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      typography: Typography.material2021(),
    );

    return base.copyWith(
      scaffoldBackgroundColor: black && isDark
          ? Colors.black
          : scheme.surfaceContainerLowest,
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size.square(48)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Ui.sheet)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: Ui.shape,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Ui.button,
          shape: Ui.shape,
        ),
      ),
      listTileTheme: const ListTileThemeData(
        minTileHeight: 56,
        contentPadding: EdgeInsets.symmetric(horizontal: Ui.inset),
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle:
            (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                .copyWith(statusBarColor: Colors.transparent),
        iconTheme: IconThemeData(color: scheme.onSurface),
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontSize: 20,
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.5,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Ui.button,
          padding: const EdgeInsets.symmetric(
            horizontal: Ui.inset,
            vertical: 12,
          ),
          shape: Ui.shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Ui.card),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        constraints: const BoxConstraints(minHeight: 56),
        contentPadding: const EdgeInsets.all(Ui.inset),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Ui.small),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Ui.small),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Ui.small),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return base.textTheme.labelMedium?.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          );
        }),
      ),
    );
  }
}
