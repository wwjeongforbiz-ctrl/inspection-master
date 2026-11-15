import 'package:flutter/material.dart';

/// 고급/전문적 톤의 컬러 시스템.
/// - 베이스: 딥 네이비 잉크 + 차콜 (형광감 없는 저채도 톤)
/// - 포인트: 실버/스틸 블루 (accent) — 프리미엄 하이라이트용 (노란/주황 계열 배제)
/// - 판정 색상(OK/NG/N-A): 세미틱(짙은 에메랄드/브릭레드/슬레이트)로 차분하게 표현
class AppColors {
  // ---- Ink / Navy 계열 (헤더, 강조 텍스트, 다크 패널) ----
  static const primary = Color(0xFF16233D); // Deep Navy Ink
  static const primaryLight = Color(0xFF2C4468); // Navy Steel
  static const primaryDark = Color(0xFF0A1220); // Almost-black Navy (다크 패널)

  // ---- 프리미엄 포인트 컬러 (실버/스틸 블루 — 골드 대체) ----
  static const accent = Color(0xFF8FA6C7); // Muted Silver-Blue
  static const accentDark = Color(0xFF5E7699); // Steel Blue (진한 톤)
  static const accentSoft = Color(0xFFDCE4F0); // 실버 블루 소프트 배경

  // ---- 판정 색상 (세미틱, 저채도) ----
  static const ok = Color(0xFF2F7D5B); // Deep Emerald
  static const ng = Color(0xFFB3433E); // Deep Brick Red
  static const na = Color(0xFF6B7A99); // Slate Blue-Grey (N/A, 주황/노란 배제)
  static const pending = Color(0xFFE4E1DA); // Warm Greige (미선택)
  static const pendingText = Color(0xFF6B6560);

  // ---- 배경/서페이스 ----
  static const selectedBg = Color(0xFFEEF1F6); // 진행중 항목 하이라이트 (라이트)
  static const bg = Color(0xFFF3F2EF); // Warm Ivory 배경
  static const surface = Color(0xFFFFFFFF);
  static const cardBorder = Color(0xFFE3E1DA);

  // ---- 다크 패널(태블릿 좌측 사이드바 등) 전용 ----
  static const darkSurface = Color(0xFF16233D); // 사이드바 배경
  static const darkSurfaceAlt = Color(0xFF1E2E4C); // 카드/타일 배경(다크)
  static const darkBorder = Color(0x1FFFFFFF); // 다크 패널 보더 (흰색 12%)
  static const darkTextSecondary = Color(0xB3E7EAF0); // 다크 패널 보조 텍스트
}

/// [요청 반영] "슬라이드도 말고 그냥 바로 그 화면으로 들어가지면 된다"는
/// 요청에 따라, 화면 전환 시 어떤 이동/확대 애니메이션도 주지 않고 즉시
/// 다음 화면으로 바뀌도록 하는 전환 빌더. child를 그대로 반환해 자체
/// 트랜지션 효과를 두지 않는다.
class _NoAnimationPageTransitionsBuilder extends PageTransitionsBuilder {
  const _NoAnimationPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}

class AppTheme {
  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        secondary: AppColors.accent,
      ),
      scaffoldBackgroundColor: AppColors.bg,
      // [요청 반영] 검사 이력/개정이력 등 한글이 많은 화면에서 기본
      // Roboto 폰트가 한글 글리프를 지원하지 않아 시스템 폴백 폰트로
      // 렌더링되어 다른 화면과 글자체가 다르게 보이는 문제가 있었다.
      // pubspec.yaml에 이미 번들된 NotoSansKR을 앱 전체 기본 폰트로
      // 지정해 모든 화면에서 한글 글자체를 통일한다.
      fontFamily: 'NotoSansKR',
    );
    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 1.5,
        shadowColor: AppColors.primary.withValues(alpha: 0.10),
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          textStyle: const TextStyle(letterSpacing: 0.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: AppColors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: AppColors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: AppColors.accentDark, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: AppColors.primary,
        unselectedLabelColor: Colors.grey,
        indicatorColor: AppColors.accentDark,
      ),
      // [요청 반영] "좌측 메뉴 선택할 때마다 화면이 줌인/줌아웃 되는 것처럼
      // 움직인다 / 슬라이드로 움직이는 것도 말고 그냥 바로 그 화면으로
      // 들어가지면 된다"는 요청에 따라, 모든 플랫폼에서 전환 애니메이션
      // 없이 즉시 화면이 바뀌도록 한다.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.iOS: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.windows: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.macOS: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.linux: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.fuchsia: _NoAnimationPageTransitionsBuilder(),
        },
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
