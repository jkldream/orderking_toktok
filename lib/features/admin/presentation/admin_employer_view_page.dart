import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/admin/application/admin_aggregate.dart';
import 'package:order_king/features/common/contacts/presentation/contacts_ledger_page.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';

/// 관리자가 고른 업체 화면을 **읽기 전용**으로 엽니다.
///
/// 업체가 보는 화면(스케줄 · 구인 · 인맥)을 그 업체 데이터로 그대로 띄우되,
/// 위에 "관리자 열람 · 읽기 전용" 배너를 두고 추가/수정/삭제 버튼을 숨깁니다.
/// (별도의 상세 화면을 새로 만들지 않습니다)
class AdminEmployerViewPage extends ConsumerWidget {
  const AdminEmployerViewPage({super.key, required this.employerId});

  final String employerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employer = ref.watch(adminEmployerByIdProvider(employerId));
    final region = employer == null
        ? null
        : Mocks.adminRegionByCode(employer.regionCode);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.darkNavy,
        appBar: AppBar(
          backgroundColor: AppColors.navySurface,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: '뒤로',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            employer?.name ?? '업체 화면',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: employer == null
            ? Center(
                child: Text(
                  '업체를 찾을 수 없습니다.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReadOnlyBanner(
                    subtitle:
                        '${region?.name ?? '-'} · '
                        '현장 ${employer.siteCount} · 공고 ${employer.jobCount} · '
                        '이번 달 ${_poom(employer.monthPoom)}품',
                  ),
                  Material(
                    color: AppColors.navySurface,
                    child: TabBar(
                      labelColor: AppColors.gold,
                      unselectedLabelColor: AppColors.textSecondary,
                      indicatorColor: AppColors.gold,
                      tabs: const [
                        Tab(text: '스케줄'),
                        Tab(text: '구인'),
                        Tab(text: '인맥'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        // 업체 스케줄 — 그 업체의 현장으로 채운 읽기 전용 달력
                        ProviderScope(
                          overrides: [
                            employerSitesProvider.overrideWith(
                              (ref) => EmployerSitesNotifier(
                                initialSites: employer.sites,
                              ),
                            ),
                          ],
                          child: const EmployerCalendarPage(readOnly: true),
                        ),
                        // 업체 구인 — 그 업체가 올린 공고만, 지원 버튼 없이
                        ProviderScope(
                          overrides: [
                            jobBoardJobsProvider.overrideWith(
                              (ref) => JobBoardJobsNotifier(
                                initialJobs: employer.jobs,
                              ),
                            ),
                            jobBoardFilterProvider.overrideWith(
                              (ref) => JobBoardFilterNotifier(),
                            ),
                          ],
                          child: const JobBoardPage(readOnly: true),
                        ),
                        // 업체 인맥 — 그 업체가 저장한 기술자 장부
                        ContactsLedgerPage(
                          contacts: employer.contacts,
                          readOnly: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

String _poom(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

class _ReadOnlyBanner extends StatelessWidget {
  const _ReadOnlyBanner({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      color: AppColors.goldSoft,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, size: 18, color: AppColors.gold),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '관리자 열람 · 읽기 전용',
                  style: textTheme.labelMedium!.copyWith(
                    color: AppColors.gold,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.hairline),
                Text(
                  subtitle,
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
