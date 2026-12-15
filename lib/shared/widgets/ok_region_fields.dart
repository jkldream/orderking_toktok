import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 활동 지역 — 시/도 고르기 + 시/군/구 입력.
///
/// 프로필(기술자)과 회사 정보(업체)가 같이 씁니다.
/// 값은 화면(State)이 들고 있고, 이 위젯은 보여 주고 알려 주기만 합니다.
class OkRegionFields extends StatelessWidget {
  const OkRegionFields({
    super.key,
    required this.sido,
    required this.sigungu,
    required this.onSidoChanged,
    required this.onSigunguChanged,
  });

  /// 시/도 목록 (짧은 이름)
  static const sidoOptions = [
    '서울',
    '경기',
    '인천',
    '부산',
    '대구',
    '광주',
    '대전',
    '울산',
    '세종',
    '강원',
    '충북',
    '충남',
    '전북',
    '전남',
    '경북',
    '경남',
    '제주',
  ];

  final String sido;
  final String sigungu;
  final ValueChanged<String?> onSidoChanged;
  final ValueChanged<String> onSigunguChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          // 값이 바뀌면 새로 그려 고른 값이 그대로 보이게 합니다.
          key: ValueKey<String>(sido),
          initialValue: sido.isEmpty ? null : sido,
          decoration: const InputDecoration(labelText: '활동 지역 · 시/도'),
          hint: const Text('시/도 선택'),
          items: sidoOptions
              .map((v) => DropdownMenuItem(value: v, child: Text(v)))
              .toList(),
          onChanged: onSidoChanged,
        ),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          initialValue: sigungu,
          decoration: const InputDecoration(
            labelText: '활동 지역 · 시/군/구',
            hintText: '예) 화성 봉담, 성남 분당',
          ),
          textInputAction: TextInputAction.next,
          onChanged: onSigunguChanged,
        ),
      ],
    );
  }
}
