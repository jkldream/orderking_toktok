import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';

/// 지역 한 곳의 집계 — 표 한 줄과 지도 핀이 같은 값을 씁니다.
class AdminRegionAggregate {
  const AdminRegionAggregate({
    required this.region,
    required this.employers,
    required this.siteCount,
    required this.jobCount,
    required this.poom,
  });

  final AdminRegionMock region;
  final List<AdminEmployerMock> employers;

  /// 이 지역 업체들의 현장 수 합계
  final int siteCount;

  /// 이 지역 업체들의 구인공고 수 합계 (지도 핀에 찍히는 숫자)
  final int jobCount;

  /// 이번 달 품수 합계
  final double poom;

  int get employerCount => employers.length;

  String get regionName => region.name;
}

/// 전체 합계 — 표 맨 아래 '합계' 행.
class AdminAggregateTotals {
  const AdminAggregateTotals({
    required this.siteCount,
    required this.jobCount,
    required this.poom,
    required this.employerCount,
  });

  const AdminAggregateTotals.empty()
      : siteCount = 0,
        jobCount = 0,
        poom = 0,
        employerCount = 0;

  final int siteCount;
  final int jobCount;
  final double poom;
  final int employerCount;
}

/// 지역별 집계 — [Mocks.adminEmployers] 한 곳에서만 계산합니다.
final adminRegionAggregatesProvider =
    Provider<List<AdminRegionAggregate>>((ref) {
  final employers = Mocks.adminEmployers;
  return [
    for (final region in Mocks.adminRegions)
      _aggregateRegion(
        region,
        employers
            .where((employer) => employer.regionCode == region.code)
            .toList(),
      ),
  ];
});

AdminRegionAggregate _aggregateRegion(
  AdminRegionMock region,
  List<AdminEmployerMock> employers,
) {
  var sites = 0;
  var jobs = 0;
  var poom = 0.0;
  for (final employer in employers) {
    sites += employer.siteCount;
    jobs += employer.jobCount;
    poom += employer.monthPoom;
  }
  return AdminRegionAggregate(
    region: region,
    employers: employers,
    siteCount: sites,
    jobCount: jobs,
    poom: poom,
  );
}

final adminAggregateTotalsProvider = Provider<AdminAggregateTotals>((ref) {
  final rows = ref.watch(adminRegionAggregatesProvider);
  var sites = 0;
  var jobs = 0;
  var poom = 0.0;
  var employers = 0;
  for (final row in rows) {
    sites += row.siteCount;
    jobs += row.jobCount;
    poom += row.poom;
    employers += row.employerCount;
  }
  return AdminAggregateTotals(
    siteCount: sites,
    jobCount: jobs,
    poom: poom,
    employerCount: employers,
  );
});

/// 지역 표에서 지역을 누르면 업체 목록이 그 지역만 걸러집니다.
/// null이면 전체.
final adminRegionFilterProvider = StateProvider<String?>((ref) => null);

/// 업체 목록 (지역 필터 적용).
final adminEmployerListProvider = Provider<List<AdminEmployerMock>>((ref) {
  final code = ref.watch(adminRegionFilterProvider);
  final employers = Mocks.adminEmployers;
  if (code == null) return employers;
  return employers.where((employer) => employer.regionCode == code).toList();
});

/// 업체 한 곳 — 읽기 전용 화면이 씁니다.
final adminEmployerByIdProvider =
    Provider.family<AdminEmployerMock?, String>((ref, id) {
  return Mocks.adminEmployerById(id);
});
