import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

void main() {
  late JobRegistrationNotifier notifier;

  setUp(() {
    notifier = JobRegistrationNotifier();
  });

  tearDown(() {
    notifier.dispose();
  });

  test('초기 상태는 3등급 슬롯과 기본 일정을 갖는다', () {
    final state = notifier.state;
    expect(state.gradeSlots.length, 3);
    expect(state.gradeSlots.map((s) => s.skillLevel.label).toList(),
        ['초공', '준공', '기공']);
    expect(state.totalHeadcount, greaterThan(0));
    expect(state.workDays, 3);
  });

  test('등급별 인원·일당 변경이 요약·총액에 반영된다', () {
    notifier.setGradeHeadcount(SkillLevel.senior, 2);
    notifier.setGradeWageManwon(SkillLevel.senior, 25);

    expect(notifier.state.summaryRecruitLabel, contains('기공 2명'));
    expect(notifier.state.estimatedTotalWon, 25 * 10000 * 2 * notifier.state.workDays);
  });

  test('canSubmit은 필수값·지급 방식·일당·PhoneGuard를 검사한다', () {
    expect(notifier.state.canSubmit, isFalse);

    notifier.setSiteName('테스트 현장');
    notifier.setTrade('목공');
    notifier.setAddress(region: '서울 강남', addressDetail: '상세주소');
    // 지급 방식이 비어 있으면 아직 등록할 수 없습니다.
    expect(notifier.state.missingLabels, contains('지급 방식'));
    expect(notifier.state.canSubmit, isFalse);

    notifier.selectPayment('당일');
    expect(notifier.state.canSubmit, isTrue);

    notifier.setDescription('연락 01012345678');
    expect(notifier.state.canSubmit, isFalse);
  });

  test('buildJobPosting은 등록값을 JobPostingMock에 매핑한다', () {
    notifier.setSiteName('분당 테스트');
    notifier.setTrade('타일');
    notifier.setAddress(region: '경기 성남', addressDetail: '분당구 정자동');
    notifier.setRecruitAsTeam(true);
    notifier.selectPayment('당일');
    notifier.setDescription('작업 상세');

    final job = notifier.buildJobPosting();
    expect(job, isNotNull);
    expect(job!.siteName, '분당 테스트');
    expect(job.tradeName, '타일');
    expect(job.region, '경기 성남');
    expect(job.addressDetail, '분당구 정자동');
    expect(job.recruitAsTeam, isTrue);
    expect(job.paymentMethods, contains('당일'));
    expect(job.gradeRequirements, isNotEmpty);
    expect(job.headcount, notifier.state.totalHeadcount);
    expect(job.skillLevel, SkillLevel.senior);
    expect(job.workStartTime, '08:00');
    expect(job.workEndTime, '17:00');
  });
}
