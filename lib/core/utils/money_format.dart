/// 금액·품수 표기 — 화면마다 같은 모양으로 찍히게 한 곳에 둡니다.
abstract final class MoneyFormat {
  MoneyFormat._();

  /// 3120000 → '3,120,000원'
  static String won(int value) {
    final s = value.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${value < 0 ? '-' : ''}${buf.toString()}원';
  }

  /// 1.0 → '1', 0.5 → '0.5'
  static String poom(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}
