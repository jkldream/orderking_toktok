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

  test('초기 상태는 3등급 슬롯(기공 선택 · 총 1명)과 기본 일정을 갖는다', () {
    final state = notifier.state;
    expect(state.gradeSlots.length, 3);
    expect(state.gradeSlots.map((s) => s.skillLevel.label).toList(),
        ['기공', '준공', '초공']);
    // 기본은 기공 1명 (2026-12-19 팀장 지시 — 모집 등급 복수 선택 + 총 인원)
    expect(state.gradeSlots.where((s) => s.selected).map((s) => s.skillLevel),
        [SkillLevel.senior]);
    expect(state.totalHeadcount, 1);
    expect(state.workDays, 3);
  });

  test('모집 등급을 복수로 열고 총 인원·일당 변경이 요약·총액에 반영된다', () {
    notifier.toggleGradeSelected(SkillLevel.mid); // 기공·준공
    notifier.setTotalHeadcount(2);
    notifier.setGradeWageManwon(SkillLevel.senior, 25);

    expect(notifier.state.recruitGradeLabel, '기공·준공');
    expect(notifier.state.recruitHeadcountLabel, '기공·준공 · 2명');
    expect(notifier.state.summaryRecruitLabel, contains('기공·준공 · 2명'));
    // 총 인원 × 열어 둔 등급 중 가장 높은 일당 × 근무일수
    expect(
      notifier.state.estimatedTotalWon,
      25 * 10000 * 2 * notifier.state.workDays,
    );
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

    // 모집 등급을 모두 끄면 등록할 수 없습니다.
    notifier.setGradeSelected(SkillLevel.senior, false);
    expect(notifier.state.missingLabels, contains('모집 등급'));
    expect(notifier.state.canSubmit, isFalse);
    notifier.setGradeSelected(SkillLevel.senior, true);

    // 총 모집 인원 0명은 등록할 수 없습니다.
    notifier.setTotalHeadcount(0);
    expect(notifier.state.missingLabels, contains('모집 인원'));
    notifier.setTotalHeadcount(1);

    notifier.setDescription('연락 01012345678');
    expect(notifier.state.canSubmit, isFalse);
  });

  test('buildJobPosting은 모집 등급 목록·총 인원·등급별 일당을 담는다', () {
    notifier.setSiteName('분당 테스트');
    notifier.setTrade('타일');
    notifier.setAddress(region: '경기 성남', addressDetail: '분당구 정자동');
    notifier.setRecruitAsTeam(true);
    notifier.selectPayment('당일');
    notifier.setDescription('작업 상세');
    // 기공·준공 중 1명 — 복수 등급 공개 모집
    notifier.toggleGradeSelected(SkillLevel.mid);
    notifier.setGradeWageManwon(SkillLevel.mid, 23);
    notifier.setTotalHeadcount(1);

    final job = notifier.buildJobPosting();
    expect(job, isNotNull);
    expect(job!.siteName, '분당 테스트');
    expect(job.tradeName, '타일');
    expect(job.region, '경기 성남');
    expect(job.addressDetail, '분당구 정자동');
    expect(job.recruitAsTeam, isTrue);
    expect(job.paymentMethods, contains('당일'));
    expect(job.recruitGrades, [SkillLevel.senior, SkillLevel.mid]);
    expect(job.recruitGradeLabel, '기공·준공');
    expect(job.recruitHeadcountLabel, '기공·준공 · 1명');
    expect(job.headcount, 1);
    expect(job.gradeRequirements, isNotEmpty);
    expect(job.dailyWageForGrade('준공'), 230000);
    expect(job.dailyWageForGrade('기공'), 250000);
    expect(job.skillLevel, SkillLevel.senior);
    expect(job.workStartTime, '08:00');
    expect(job.workEndTime, '17:00');
  });

  test('prefill(시뮬레이션)은 인원이 있는 등급을 열고 그 합을 총 인원으로 채운다', () {
    final now = DateTime.now();
    notifier.applyPrefill(
      JobPrefillData(
        siteId: 'site-x',
        siteName: '봉담 현장',
        trade: '목공',
        startDate: now,
        endDate: now.add(const Duration(days: 2)),
        senior: 2,
        mid: 1,
        seniorWageWon: 250000,
        midWageWon: 200000,
      ),
    );
    final state = notifier.state;
    expect(state.totalHeadcount, 3);
    expect(state.recruitGradeLabel, '기공·준공');
  });
}
