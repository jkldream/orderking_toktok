import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/phone_guard.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 현장 한마디 섹션 상태 (목록 + 입력 초안). PhoneGuard는 Notifier에서만 호출.
class SiteCommentSectionState {
  const SiteCommentSectionState({
    required this.comments,
    this.draft = '',
    this.hasPhone = false,
  });

  final List<SiteCommentMock> comments;
  final String draft;
  final bool hasPhone;

  static const maxLength = 20;

  bool get canSubmit =>
      draft.trim().isNotEmpty && !hasPhone && draft.trim().length <= maxLength;

  SiteCommentSectionState copyWith({
    List<SiteCommentMock>? comments,
    String? draft,
    bool? hasPhone,
  }) {
    return SiteCommentSectionState(
      comments: comments ?? this.comments,
      draft: draft ?? this.draft,
      hasPhone: hasPhone ?? this.hasPhone,
    );
  }
}

class SiteCommentSectionNotifier
    extends StateNotifier<SiteCommentSectionState> {
  SiteCommentSectionNotifier(List<SiteCommentMock> initial)
    : super(SiteCommentSectionState(comments: List.of(initial)));

  void onTextChanged(String value) {
    final clipped = value.length > SiteCommentSectionState.maxLength
        ? value.substring(0, SiteCommentSectionState.maxLength)
        : value;
    state = state.copyWith(
      draft: clipped,
      hasPhone: PhoneGuard.containsPhoneNumber(clipped),
    );
  }

  /// 목업 세션에만 반영. 서버 연동 전.
  bool submit({required String authorNickname}) {
    if (!state.canSubmit) return false;
    final next = SiteCommentMock(
      id: 'local-${DateTime.now().millisecondsSinceEpoch}',
      authorNickname: authorNickname,
      content: state.draft.trim(),
    );
    state = state.copyWith(
      comments: [...state.comments, next],
      draft: '',
      hasPhone: false,
    );
    return true;
  }
}

final siteCommentSectionProvider = StateNotifierProvider.autoDispose
    .family<SiteCommentSectionNotifier, SiteCommentSectionState, String>((
      ref,
      jobId,
    ) {
      final matches = Mocks.jobPostings.where((j) => j.id == jobId);
      final initial = matches.isEmpty
          ? const <SiteCommentMock>[]
          : matches.first.comments;
      return SiteCommentSectionNotifier(initial);
    });
