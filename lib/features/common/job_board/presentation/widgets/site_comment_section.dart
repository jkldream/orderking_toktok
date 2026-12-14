import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/phone_guard.dart';
import 'package:order_king/features/common/job_board/application/site_comment_section_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 지원하기 아래 — 현장 한마디 (20자 · PhoneGuard)
class SiteCommentSection extends ConsumerStatefulWidget {
  const SiteCommentSection({super.key, required this.jobId});

  final String jobId;

  @override
  ConsumerState<SiteCommentSection> createState() => _SiteCommentSectionState();
}

class _SiteCommentSectionState extends ConsumerState<SiteCommentSection> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }


  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(siteCommentSectionProvider(widget.jobId));
    final notifier = ref.read(
      siteCommentSectionProvider(widget.jobId).notifier,
    );

    ref.listen<SiteCommentSectionState>(
      siteCommentSectionProvider(widget.jobId),
      (prev, next) {
        if (prev?.draft != next.draft && _controller.text != next.draft) {
          _controller.value = TextEditingValue(
            text: next.draft,
            selection: TextSelection.collapsed(offset: next.draft.length),
          );
        }
      },
    );

    final roots = state.comments.where((c) => c.parentId == null).toList();
    final repliesByParent = <String, List<SiteCommentMock>>{};
    for (final c in state.comments.where((c) => c.parentId != null)) {
      repliesByParent.putIfAbsent(c.parentId!, () => []).add(c);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('현장 한마디', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text('20자 이내 짧은 질문·답변', style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          if (roots.isEmpty)
            Text(
              '아직 한마디가 없습니다. 궁금한 점을 남겨 보세요.',
              style: textTheme.bodySmall,
            )
          else
            ...roots.map((root) {
              final replies = repliesByParent[root.id] ?? const [];
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CommentLine(comment: root),
                    ...replies.map(
                      (r) => Padding(
                        padding: const EdgeInsets.only(
                          left: AppSpacing.md,
                          top: AppSpacing.xxs,
                        ),
                        child: _CommentLine(comment: r, isReply: true),
                      ),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  maxLength: SiteCommentSectionState.maxLength,
                  onChanged: notifier.onTextChanged,
                  decoration: const InputDecoration(
                    hintText: '예: 주차 되나요?',
                    isDense: true,
                    counterText: '',
                  ),
                  style: textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: state.canSubmit
                    ? () => notifier.submit(authorNickname: '나')
                    : null,
                child: const Text('등록'),
              ),
            ],
          ),
          if (state.hasPhone) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              PhoneGuard.warningMessage,
              style: textTheme.bodySmall!.copyWith(color: AppColors.warning),
            ),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${state.draft.length}/${SiteCommentSectionState.maxLength}',
              style: textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentLine extends StatelessWidget {
  const _CommentLine({required this.comment, this.isReply = false});

  final SiteCommentMock comment;
  final bool isReply;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final prefix = isReply || comment.isAuthorReply ? '↳ ' : '';
    final role = comment.isAuthorReply ? ' (사장님)' : '';

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$prefix${comment.authorNickname}$role ',
            style: textTheme.labelMedium,
          ),
          TextSpan(text: comment.content, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}
