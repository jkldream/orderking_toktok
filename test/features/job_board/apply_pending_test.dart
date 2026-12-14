import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';

void main() {
  test('applyToJobPending는 안내 메시지를 반환한다', () {
    expect(applyToJobPending('job-1'), jobApplyPendingMessage);
    expect(applyToJobPending(''), jobApplyPendingMessage);
  });
}
