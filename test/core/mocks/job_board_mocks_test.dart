import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/demo_data.dart';

void main() {
  group('job_board_mocks', () {
    test('Mocks.jobPostings는 1건 이상이고 필수 필드가 있다', () {
      final jobs = Mocks.jobPostings;
      expect(jobs.length, greaterThanOrEqualTo(1));
      expect(jobs.length, 7);

      final first = jobs.first;
      expect(first.siteName, isNotEmpty);
      expect(first.dailyWage, greaterThan(0));
      expect(first.tradeName, isNotEmpty);
      expect(first.employer.nickname, isNotEmpty);
    });

    test('필터 옵션과 공고 trade/region이 연결된다', () {
      for (final job in Mocks.jobPostings) {
        expect(Mocks.tradeOptions, contains(job.tradeName));
        expect(Mocks.regionOptions, contains(job.region));
      }
    });

    test('Mocks.employers는 공고 employer와 연결된다', () {
      expect(Mocks.employers, isNotEmpty);
      final ids = Mocks.employers.map((e) => e.profileId).toSet();
      for (final job in Mocks.jobPostings) {
        expect(ids, contains(job.employer.profileId));
      }
    });
  });

  group('job_register_mocks', () {
    test('등록 공정·등급 옵션이 비어 있지 않다', () {
      expect(Mocks.registerTradeOptions, isNotEmpty);
      expect(Mocks.registerSkillLevels, containsAll(['초공', '준공', '기공']));
    });
  });
}
