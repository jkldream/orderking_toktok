import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 현장 등록 시트 — 현장 이름 한 줄로 시작합니다.
///
/// 업체 스케줄의 빈 상태('현장 등록')에서 열리고, [추가]를 누르면
/// 고른 이름을 돌려줍니다. (실제 등록은 부르는 쪽이 notifier로)
class SiteAddSheet extends StatefulWidget {
  const SiteAddSheet({super.key});

  @override
  State<SiteAddSheet> createState() => _SiteAddSheetState();
}

class _SiteAddSheetState extends State<SiteAddSheet> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '현장명을 입력해 주세요.');
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '현장 등록',
            style: textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '현장 이름만 넣으면 오늘부터 일주일 막대로 달력에 섭니다. '
            '나중에 기간·공종을 고칠 수 있습니다.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: '현장 이름',
              hintText: '예) 봉담 아파트 목공',
              errorText: _error,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(_error!, style: textTheme.labelSmall),
            ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: AppSpacing.xxl,
            child: ElevatedButton(onPressed: _submit, child: const Text('추가')),
          ),
        ],
      ),
    );
  }
}
