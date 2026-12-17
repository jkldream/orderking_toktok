import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:order_king/core/utils/phone_number.dart';
import 'package:url_launcher/url_launcher.dart';

/// 전화 버튼 공통 처리.
///
/// 구름이 2차 검수 2.2: 전화 버튼이 무반응이던 문제.
/// - `tel:` 실행을 먼저 시도하고,
/// - 웹·인앱 브라우저·테스트처럼 전화 앱을 열 수 없는 환경에서는
///   **전화번호가 담긴 안내 다이얼로그**를 반드시 띄웁니다(번호 복사 포함).
///
/// 이전에는 `launchUrl`이 false를 돌려주거나 예외를 던져도 아무것도 하지 않아
/// 버튼이 죽은 것처럼 보였습니다. 이제 모든 전화 버튼이 이 한 곳을 지납니다.
abstract final class TelLauncher {
  TelLauncher._();

  /// 테스트에서 갈아끼우는 실행기 — 기본은 `url_launcher`.
  @visibleForTesting
  static Future<bool> Function(Uri uri)? debugLauncher;

  static Future<bool> _open(Uri uri) async {
    final launcher = debugLauncher;
    if (launcher != null) return launcher(uri);
    try {
      return await launchUrl(uri);
    } catch (_) {
      return false;
    }
  }

  /// 전화 걸기.
  ///
  /// 돌려주는 값: true = 전화 앱을 열었다, false = 안내 다이얼로그를 띄웠다.
  /// [name]을 주면 안내 다이얼로그에 '누구 번호인지'를 함께 보여 줍니다.
  static Future<bool> call(
    BuildContext context,
    String rawPhone, {
    String? name,
  }) async {
    final display = rawPhone.trim();
    final digits = PhoneNumber.telDigits(display);
    final messenger = ScaffoldMessenger.maybeOf(context);

    if (digits.isEmpty) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('전화번호가 없습니다.')),
      );
      return false;
    }

    if (await _open(Uri(scheme: 'tel', path: digits))) return true;
    if (!context.mounted) return false;
    await _showFallback(context, display, digits: digits, name: name);
    return false;
  }

  static Future<void> _showFallback(
    BuildContext context,
    String display, {
    required String digits,
    String? name,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        return AlertDialog(
          key: const Key('tel-fallback-dialog'),
          title: const Text('전화 연결'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (name != null && name.trim().isNotEmpty) ...[
                Text(name, style: textTheme.bodyMedium),
                const SizedBox(height: 2),
              ],
              SelectableText(
                display,
                key: const Key('tel-fallback-number'),
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                '이 환경에서는 전화 앱을 바로 열 수 없습니다.\n'
                '번호를 복사해 휴대폰에서 걸어 주세요.',
                style: textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('tel-copy-number'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: display)).catchError((
                  Object _,
                ) {});
                Navigator.of(dialogContext).pop();
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(content: Text('전화번호를 복사했습니다 · $display')),
                );
              },
              child: const Text('번호 복사'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('닫기'),
            ),
          ],
        );
      },
    );
  }
}
