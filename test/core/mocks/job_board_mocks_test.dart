import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/job_board_mocks.dart';
import 'package:order_king/core/mocks/job_register_mocks.dart';

void main() {
  group('job_board_mocks', () {
    test('mockJobs는 1건 이상이고 필수 필드가 있다', () {
      final jobs = mockJobs;
      expect(jobs.length, greaterThanOrEqualTo(1));
      expect(jobs.length, 6);

      final first = jobs.first;
      expect(first.siteName, isNotEmpty);
      expect(first.dailyWage, greaterThan(0));
      expect(first.tradeName, isNotEmpty);
      expect(first.employer.nickname, isNotEmpty);
    });

    test('필터 옵션과 공고 trade/region이 연결된다', () {
      for (final job in mockJobs) {
        expect(mockTradeOptions, contains(job.tradeName));
        expect(mockRegionOptions, contains(job.region));
      }
    });

    test('mockEmployers는 공고 employer와 연결된다', () {
      expect(mockEmployers, isNotEmpty);
      final ids = mockEmployers.map((e) => e.profileId).toSet();
      for (final job in mockJobs) {
        expect(ids, contains(job.employer.profileId));
      }
    });
  });

  group('job_register_mocks', () {
    test('등록 공정·등급 옵션이 비어 있지 않다', () {
      expect(mockRegisterTradeOptions, isNotEmpty);
      expect(mockRegisterSkillLevels, containsAll(['초공', '준공', '기공']));
    });
  });
}
