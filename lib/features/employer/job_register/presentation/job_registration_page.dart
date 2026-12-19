import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/phone_number.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/phone_guard.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/grade_counter_row.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/job_register_section.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/register_select_chip.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 구인공고 등록 — 전체 화면 (상단 메뉴 없음, 뒤로가기)
class JobRegistrationPage extends ConsumerStatefulWidget {
  const JobRegistrationPage({super.key});

  @override
  ConsumerState<JobRegistrationPage> createState() =>
      _JobRegistrationPageState();
}

class _JobRegistrationPageState extends ConsumerState<JobRegistrationPage> {
  final _siteController = TextEditingController();
  final _addressDetailController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _employerNameController = TextEditingController();
  final _employerPhoneController = TextEditingController();
  final _equipmentController = TextEditingController();
  final _dateFormat = DateFormat('yyyy.MM.dd');
  final _wageFormat = NumberFormat('#,###');

  /// 현장명을 한 번이라도 만진 뒤 비어 있으면 인라인 오류를 띄웁니다.
  bool _siteNameTouched = false;

  @override
  void initState() {
    super.initState();
    final form = ref.read(jobRegistrationProvider);
    _siteController.text = form.siteName;
    _addressDetailController.text = form.addressDetail;
    _descriptionController.text = form.description;
    _employerNameController.text = form.employerName;
    _employerPhoneController.text = form.employerPhone;

    // 팔레트·인력배치 시뮬레이션에서 넘어온 값이 있으면 먼저 채웁니다.
    // initState(빌드 중)에서 바로 provider를 바꾸면 Riverpod가 막으므로
    // 첫 프레임 뒤에 적용합니다.
    final prefill = ref.read(jobRegistrationPrefillProvider);
    if (prefill != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyPrefill(prefill);
        ref.read(jobRegistrationPrefillProvider.notifier).state = null;
      });
    }
  }

  /// prefill(인력배치·공고 수정·공고 복제·최근 공고)을 적용하고, 저장된 현장이
  /// 있으면 `기존 현장 불러오기` 상태로 연결합니다 (2026-12-19 재검수 4).
  void _applyPrefill(JobPrefillData prefill) {
    final notifier = ref.read(jobRegistrationProvider.notifier);
    notifier.applyPrefill(prefill);
    // 공고에서 넘어온 prefill(수정·복제·최근 공고)에만 저장된 현장을 자동 매칭합니다.
    // 인력배치 팔레트에서 넘어온 prefill은 주소가 비어 있어 사용자가 주소를 고르는
    // `새 현장 입력` 상태를 그대로 둡니다.
    final hasJobAddress =
        prefill.addressDetail.trim().isNotEmpty ||
        prefill.region.trim().isNotEmpty;
    final sites = ref.read(employerSitesProvider).sites;
    final matched = hasJobAddress
        ? matchSavedSiteForPrefill(prefill, sites)
        : null;
    if (matched != null) {
      notifier.linkSavedSite(matched.id);
      // 저장 현장에 연결했으면 그 현장의 기본 주소·좌표를 그대로 씁니다.
      final siteAddress = matched.address.trim();
      if (siteAddress.isNotEmpty) {
        final option = Mocks.addressOptionForAddress(siteAddress);
        notifier.setAddress(
          region: Mocks.regionForSiteAddress(siteAddress),
          addressDetail: siteAddress,
          latitude: matched.latitude ?? option?.latitude ?? prefill.latitude,
          longitude: matched.longitude ?? option?.longitude ?? prefill.longitude,
        );
      }
    } else if (hasJobAddress && prefill.siteId.isNotEmpty) {
      // 목록에 없는 현장 id가 남아 저장된 현장 선택 칸이 빈 채로 뜨지 않게 합니다.
      notifier.unlinkMissingSite();
    }
    final filled = ref.read(jobRegistrationProvider);
    _siteController.text = filled.siteName;
    _addressDetailController.text = filled.addressDetail;
    _descriptionController.text = filled.description;
    _employerNameController.text = filled.employerName;
    _employerPhoneController.text = filled.employerPhone;
  }

  @override
  void dispose() {
    _siteController.dispose();
    _addressDetailController.dispose();
    _descriptionController.dispose();
    _employerNameController.dispose();
    _employerPhoneController.dispose();
    _equipmentController.dispose();
    super.dispose();
  }

  /// 요청 장비 칩에 없는 준비물을 직접 입력해 더합니다 (2026-12-19 조민2 검수 2).
  /// 쉼표로 여러 개를 한 번에 적으면 나눠서 넣습니다.
  void _addCustomEquipment() {
    final text = _equipmentController.text.trim();
    if (text.isEmpty) return;
    final notifier = ref.read(jobRegistrationProvider.notifier);
    for (final part in text.split(',')) {
      final item = part.trim();
      if (item.isNotEmpty) notifier.addEquipment(item);
    }
    _equipmentController.clear();
  }

  Future<void> _pickMockAddress() async {
    final picked = await showModalBottomSheet<MockAddressOption>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: Mocks.addressOptions
                .map(
                  (a) => ListTile(
                    title: Text(a.region),
                    subtitle: Text(a.fullAddress),
                    onTap: () => Navigator.pop(context, a),
                  ),
                )
                .toList(),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    ref
        .read(jobRegistrationProvider.notifier)
        .setAddress(
          region: picked.region,
          addressDetail: picked.fullAddress,
          latitude: picked.latitude,
          longitude: picked.longitude,
        );
    _addressDetailController.text = picked.fullAddress;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final form = ref.read(jobRegistrationProvider);
    final initial = isStart
        ? (form.workStartDate ?? DateTime.now())
        : (form.workEndDate ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    final notifier = ref.read(jobRegistrationProvider.notifier);
    if (isStart) {
      notifier.setWorkStartDate(picked);
    } else {
      notifier.setWorkEndDate(picked);
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final form = ref.read(jobRegistrationProvider);
    final parts = (isStart ? form.workStartTime : form.workEndTime).split(':');
    final initial = TimeOfDay(
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final notifier = ref.read(jobRegistrationProvider.notifier);
    if (isStart) {
      notifier.setWorkStartTime(formatted);
    } else {
      notifier.setWorkEndTime(formatted);
    }
  }

  void _submit() {
    final notifier = ref.read(jobRegistrationProvider.notifier);
    notifier.setSiteName(_siteController.text);
    notifier.setDescription(_descriptionController.text);
    notifier.setEmployerName(_employerNameController.text);
    notifier.setEmployerPhone(_employerPhoneController.text);

    final built = notifier.buildJobPosting();
    if (built == null) return;
    var job = built;

    final form = ref.read(jobRegistrationProvider);

    // 공고 수정 — 기존 공고를 같은 id·차수·현장으로 업데이트합니다
    // (2026-12-19 재검수 지시: 지원자 0명인 내 모집 중 공고).
    if (form.isEditing) {
      final jobsNotifier = ref.read(jobBoardJobsProvider.notifier);
      final existing = jobsNotifier.byId(form.editingJobId);
      if (existing == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('수정할 공고를 찾을 수 없습니다.')));
        return;
      }
      final updated = job.copyWith(
        id: existing.id,
        // 화면에서 고른 현장(기존 현장 불러오기로 바꾼 경우 포함)을 그대로 반영합니다.
        siteId: job.siteId.isNotEmpty ? job.siteId : existing.siteId,
        round: existing.round,
        status: existing.status,
        employer: existing.employer,
        isHidden: existing.isHidden,
        hiddenAt: existing.hiddenAt,
        hiddenBy: existing.hiddenBy,
        isPrivate: existing.isPrivate,
        entryPath: existing.entryPath,
      );
      jobsNotifier.update(updated);
      ref.read(expandedJobIdProvider.notifier).state = updated.id;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('구인공고를 수정했습니다: ${updated.siteName}')),
      );
      return;
    }

    // 등록한 공고의 현장·공종·인원이 **스케줄표에도 함께** 올라갑니다 (검수 25).
    // 복수 등급 공개 모집은 등급별 정원이 없어서, 가장 높은 모집 등급에
    // 총 인원을 둡니다 (2026-12-19 팀장 지시 — `기공·준공 · 1명`).
    int headOf(SkillLevel level) {
      final selected = form.selectedSlots;
      if (selected.isEmpty) return 0;
      return selected.first.skillLevel == level ? form.totalHeadcount : 0;
    }

    int wageOf(SkillLevel level) {
      for (final r in job.gradeRequirements) {
        if (r.skillLevel == level) return r.dailyWageWon;
      }
      return 0;
    }

    final siteId = ref
        .read(employerSitesProvider.notifier)
        .ensureSiteFromJob(
          siteId: job.siteId,
          siteName: job.siteName,
          trade: job.tradeName,
          startDate: job.workStartDate,
          endDate: job.workEndDate,
          senior: headOf(SkillLevel.senior),
          mid: headOf(SkillLevel.mid),
          junior: headOf(SkillLevel.junior),
          seniorWageWon: wageOf(SkillLevel.senior) > 0
              ? wageOf(SkillLevel.senior)
              : 250000,
          midWageWon: wageOf(SkillLevel.mid) > 0
              ? wageOf(SkillLevel.mid)
              : 200000,
          juniorWageWon: wageOf(SkillLevel.junior) > 0
              ? wageOf(SkillLevel.junior)
              : 150000,
          // 공고의 기본 주소·좌표를 현장에도 함께 저장합니다 (2026-12-19 재검수).
          address: job.addressDetail,
          latitude: job.latitude,
          longitude: job.longitude,
          jobId: job.id,
        );
    job = job.copyWith(siteId: siteId);
    job = job.copyWith(
      round: ref
          .read(jobBoardJobsProvider.notifier)
          .nextRound(siteId, job.tradeName),
    );

    ref.read(jobBoardJobsProvider.notifier).addJob(job);
    ref.read(expandedJobIdProvider.notifier).state = job.id;

    Navigator.of(context).pop();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('구인공고가 등록되었습니다: ${job.siteName}')));
  }

  /// 최근(내) 공고 하나를 그대로 불러와 새 공고 폼을 채웁니다 — 날짜만 바꿔 재등록
  /// (2026-12-19 v1 기능 — 기존 공고 복제·최근 공고 빠른 재등록).
  void _applyRecentJob(JobPostingMock job) {
    _applyPrefill(JobPrefillData.fromJob(job));
  }

  Future<void> _openRecentJobs() async {
    final jobs =
        ref
            .read(jobBoardJobsProvider)
            .where(
              (j) =>
                  !j.isHidden &&
                  j.employer.profileId == Mocks.myEmployerBundle.profileId,
            )
            .toList()
          ..sort((a, b) => b.workStartDate.compareTo(a.workStartDate));
    final picked = await showModalBottomSheet<JobPostingMock>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '최근 공고 불러오기',
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '기존 공고의 조건을 그대로 채웁니다. 날짜만 바꿔 새 공고로 올려 보세요.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                if (jobs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text('불러올 공고가 없습니다.', style: textTheme.bodySmall),
                  )
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final job in jobs.take(12))
                          ListTile(
                            key: Key('job-recent-${job.id}'),
                            title: Text(job.siteName),
                            subtitle: Text(
                              '${job.tradeName} · '
                              '${_dateFormat.format(job.workStartDate)}'
                              '~${_dateFormat.format(job.workEndDate)} · '
                              '${job.statusLabelOn(DateTime.now())}',
                            ),
                            onTap: () => Navigator.of(sheetContext).pop(job),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    _applyRecentJob(picked);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 전체 watch 금지 — 섹션별 Consumer + select 로만 부분 갱신

    // 업체 프로필 비동기 로드·prefill로 구인자 이름/연락처가 바뀌면 입력칸도 맞춥니다.
    // (콜드 스타트 직후 `+ 구인공고 추가` — 2026-12-19 다현 검수 1)
    ref.listen(
      jobRegistrationProvider.select((s) => (s.employerName, s.employerPhone)),
      (_, next) {
        if (_employerNameController.text != next.$1) {
          _employerNameController.text = next.$1;
        }
        if (_employerPhoneController.text != next.$2) {
          _employerPhoneController.text = next.$2;
        }
      },
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxs,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ref.watch(
                                jobRegistrationProvider.select(
                                  (s) => s.isEditing,
                                ),
                              )
                              ? '구인공고 수정'
                              : '구인공고 등록',
                          style: textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '정확한 현장 정보를 입력하여 최적의 워커를 매칭받으세요.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                children: [
                  // 최근(내) 공고 불러오기 — 새 공고 등록일 때만 보입니다 (수정 중에는 숨김).
                  Consumer(
                    builder: (context, ref, _) {
                      final editing = ref.watch(
                        jobRegistrationProvider.select((s) => s.isEditing),
                      );
                      if (editing) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.xs,
                          AppSpacing.md,
                          0,
                        ),
                        child: OutlinedButton.icon(
                          key: const Key('job-recent-load'),
                          onPressed: _openRecentJobs,
                          icon: const Icon(Icons.history_rounded, size: 18),
                          label: const Text('최근 공고 불러오기'),
                        ),
                      );
                    },
                  ),
                  JobRegisterSection(
                    number: '01',
                    title: '현장 선택',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 01 현장 선택 — `[새 현장 입력] | [기존 현장 불러오기]` 두 버튼으로
                        // 분리했습니다 (2026-12-19 찬우 님 확정 — 드롭다운 혼재 제거).
                        Consumer(
                          builder: (context, ref, _) {
                            final saved = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.savedSiteMode,
                              ),
                            );
                            return Row(
                              children: [
                                Expanded(
                                  child: _SiteModeButton(
                                    buttonKey: const Key('job-site-mode-new'),
                                    label: '새 현장 입력',
                                    icon: Icons.add_rounded,
                                    selected: !saved,
                                    onTap: () {
                                      ref
                                          .read(
                                            jobRegistrationProvider.notifier,
                                          )
                                          .useNewSite();
                                      final form = ref.read(
                                        jobRegistrationProvider,
                                      );
                                      setState(() {
                                        _siteController.text = form.siteName;
                                        _addressDetailController.text =
                                            form.addressDetail;
                                        _siteNameTouched = false;
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: _SiteModeButton(
                                    buttonKey: const Key('job-site-mode-saved'),
                                    label: '기존 현장 불러오기',
                                    icon: Icons.folder_open_rounded,
                                    selected: saved,
                                    onTap: () {
                                      ref
                                          .read(
                                            jobRegistrationProvider.notifier,
                                          )
                                          .switchToSavedSiteMode();
                                    },
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        Consumer(
                          builder: (context, ref, _) {
                            final saved = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.savedSiteMode,
                              ),
                            );
                            if (!saved) return const SizedBox.shrink();
                            final sites = ref
                                .watch(employerSitesProvider)
                                .sites;
                            final selectedId = ref.watch(
                              jobRegistrationProvider.select((s) => s.siteId),
                            );
                            final formSiteName = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.siteName,
                              ),
                            );
                            if (sites.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.xs,
                                ),
                                child: Text(
                                  '저장된 현장이 없습니다. [새 현장 입력]으로 올려 주세요.',
                                  key: const Key('job-saved-site-empty'),
                                  style: textTheme.bodySmall,
                                ),
                              );
                            }
                            // 기기에 남은 현장을 되살리면(hydrate) 같은 이름의 시드 현장 대신
                            // 옛 현장이 남아 siteId가 목록에 없을 수 있습니다 — 같은 이름의
                            // 저장 현장을 골라진 것으로 보여 줍니다 (2026-12-19 재검수).
                            EmployerSiteMock? selectedSite;
                            for (final s in sites) {
                              if (s.id == selectedId) {
                                selectedSite = s;
                                break;
                              }
                            }
                            if (selectedSite == null && selectedId.isNotEmpty) {
                              final name = formSiteName.trim();
                              for (final s in sites) {
                                if (name.isNotEmpty &&
                                    s.siteName.trim() == name) {
                                  selectedSite = s;
                                  break;
                                }
                              }
                            }
                            final effectiveId = selectedSite?.id ?? '';
                            final hasSelected = selectedSite != null;
                            return Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.xs,
                              ),
                              child: DropdownButtonFormField<String>(
                                key: ValueKey(
                                  'job-saved-site-picker-$effectiveId-${sites.length}',
                                ),
                                // 360dp·긴 이름에서도 넘치지 않게 선택 칸을 폭에 맞춰 줄입니다.
                                isExpanded: true,
                                initialValue: hasSelected ? effectiveId : null,
                                decoration: const InputDecoration(
                                  labelText: '저장된 현장',
                                ),
                                hint: const Text('현장을 선택하세요'),
                                items: [
                                  for (final site in sites)
                                    DropdownMenuItem(
                                      value: site.id,
                                      child: Text(
                                        site.siteName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  EmployerSiteMock? picked;
                                  for (final site in sites) {
                                    if (site.id == value) {
                                      picked = site;
                                      break;
                                    }
                                  }
                                  if (picked == null) return;
                                  final notifier = ref.read(
                                    jobRegistrationProvider.notifier,
                                  );
                                  final siteAddress = picked.address.trim();
                                  final addressOption =
                                      Mocks.addressOptionForAddress(
                                        siteAddress,
                                      );
                                  // 저장 현장에 좌표가 있으면 그 좌표를 먼저 씁니다
                                  // (2026-12-19 재검수 — 시드 주소·좌표 1:1 저장).
                                  final siteLat =
                                      picked.latitude ?? addressOption?.latitude;
                                  final siteLng =
                                      picked.longitude ??
                                      addressOption?.longitude;
                                  final region = siteAddress.isEmpty
                                      ? ref.read(jobRegistrationProvider).region
                                      : Mocks.regionForSiteAddress(siteAddress);
                                  final addressDetail = siteAddress.isEmpty
                                      ? ref
                                            .read(jobRegistrationProvider)
                                            .addressDetail
                                      : siteAddress;
                                  notifier.applySite(
                                    siteId: picked.id,
                                    siteName: picked.siteName,
                                    region: region,
                                    addressDetail: addressDetail,
                                    startDate: picked.startDate,
                                    endDate: picked.endDate,
                                  );
                                  if (siteAddress.isNotEmpty ||
                                      siteLat != null ||
                                      siteLng != null) {
                                    notifier.setAddress(
                                      region: region,
                                      addressDetail: addressDetail,
                                      latitude: siteLat,
                                      longitude: siteLng,
                                    );
                                  }
                                  final trade = picked.processes.isEmpty
                                      ? null
                                      : picked.processes.first.name;
                                  if (trade != null) notifier.setTrade(trade);
                                  setState(() {
                                    _siteController.text = picked!.siteName;
                                    _addressDetailController.text =
                                        addressDetail;
                                  });
                                },
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Consumer(
                          builder: (context, ref, _) {
                            final saved = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.savedSiteMode,
                              ),
                            );
                            final siteName = ref.watch(
                              jobRegistrationProvider.select((s) => s.siteName),
                            );
                            return TextField(
                              key: const Key('job-site-name'),
                              controller: _siteController,
                              // 기존 현장을 불러온 경우 현장 이름은 그 현장 값을 그대로 보여 줍니다.
                              readOnly: saved,
                              decoration: InputDecoration(
                                labelText: saved ? '현장명' : '현장명(공고 제목)',
                                hintText: '예) 강남구 역삼동 아파트 인테리어 목공 공사',
                                errorText:
                                    _siteNameTouched && siteName.trim().isEmpty
                                    ? '현장명을 입력해 주세요.'
                                    : null,
                              ),
                              onChanged: (v) {
                                if (!_siteNameTouched) {
                                  setState(() => _siteNameTouched = true);
                                }
                                ref
                                    .read(jobRegistrationProvider.notifier)
                                    .setSiteName(v);
                              },
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Consumer(
                          builder: (context, ref, _) {
                            final region = ref.watch(
                              jobRegistrationProvider.select((s) => s.region),
                            );
                            final saved = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.savedSiteMode,
                              ),
                            );
                            return Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    region.isEmpty ? '현장 위치를 선택해 주세요' : region,
                                    style: textTheme.bodyMedium,
                                  ),
                                ),
                                // 기존 현장을 불러오면 주소도 그 현장 값을 그대로 씁니다.
                                if (!saved)
                                  TextButton(
                                    onPressed: _pickMockAddress,
                                    child: const Text('우편번호 찾기'),
                                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextField(
                          controller: _addressDetailController,
                          readOnly: true,
                          decoration: InputDecoration(
                            labelText: '기본 주소',
                            hintText: '우편번호 찾기로 주소를 선택해 주세요',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '※ 구인공고에는 구/동까지만 표기되며, 상세주소는 체결 후 공개됩니다.',
                          style: textTheme.bodySmall,
                        ),
                        Consumer(
                          builder: (context, ref, _) {
                            final coords = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => (s.latitude, s.longitude),
                              ),
                            );
                            if (coords.$1 == null || coords.$2 == null) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              '좌표 저장됨 (${coords.$1!.toStringAsFixed(4)}, '
                              '${coords.$2!.toStringAsFixed(4)})',
                              style: textTheme.labelSmall!.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  JobRegisterSection(
                    number: '02',
                    title: '모집 요건',
                    child: Consumer(
                      builder: (context, ref, _) {
                        final slice = ref.watch(
                          jobRegistrationProvider.select(
                            (s) => (
                              s.tradeName,
                              s.recruitAsTeam,
                              s.gradeSlots,
                              s.workStartDate,
                              s.workEndDate,
                              s.workStartTime,
                              s.workEndTime,
                              s.totalHeadcount,
                            ),
                          ),
                        );
                        final notifier = ref.read(
                          jobRegistrationProvider.notifier,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 공개 / 비공개 선택은 **보류**(2026-12-18 팀장 지시)입니다.
                            // 등록하는 공고는 언제나 공개로 올라가고, 비공개 공고는
                            // 인맥의 [새 비공개 공고로 보내기]에서만 만들어집니다.
                            DropdownButtonFormField<String>(
                              key: ValueKey(slice.$1),
                              initialValue: slice.$1,
                              decoration: const InputDecoration(
                                labelText: '공종',
                              ),
                              hint: const Text('공종 선택'),
                              items: Mocks.registerTradeOptions
                                  .map(
                                    (t) => DropdownMenuItem(
                                      value: t,
                                      child: Text(t),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) notifier.setTrade(v);
                              },
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: [
                                RegisterSelectChip(
                                  label: '팀으로 구함',
                                  selected: slice.$2,
                                  onSelected: notifier.setRecruitAsTeam,
                                ),
                              ],
                            ),
                            if (slice.$2)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.xxs,
                                ),
                                child: Text(
                                  '팀으로 구해도 등록 팀원 수는 공고에 표시되지 않습니다.',
                                  style: textTheme.labelSmall!.copyWith(
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.sm),
                            Text('모집 등급 (복수 선택)', style: textTheme.titleSmall),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              '여러 등급을 열어 두고 총 인원만 뽑을 수 있습니다 — 예) 기공·준공 중 1명',
                              style: textTheme.labelSmall!.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: [
                                for (final slot in slice.$3)
                                  RegisterSelectChip(
                                    key: Key(
                                      'job-grade-chip-${slot.skillLevel.label}',
                                    ),
                                    label: slot.skillLevel.label,
                                    selected: slot.selected,
                                    onSelected: (_) => notifier
                                        .toggleGradeSelected(slot.skillLevel),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TotalHeadcountRow(
                              headcount: slice.$8,
                              onChanged: notifier.setTotalHeadcount,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            for (final slot in slice.$3)
                              if (slot.selected)
                                GradeCounterRow(
                                  key: Key(
                                    'job-grade-wage-${slot.skillLevel.label}',
                                  ),
                                  label: '${slot.skillLevel.label} 일당',
                                  wageManwon: slot.dailyWageManwon,
                                  highlight: true,
                                  onWageChanged: (v) => notifier
                                      .setGradeWageManwon(slot.skillLevel, v),
                                ),
                            const SizedBox(height: AppSpacing.sm),
                            Text('근무 일정', style: textTheme.titleSmall),
                            const SizedBox(height: AppSpacing.xxs),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _pickDate(isStart: true),
                                    child: Text(
                                      slice.$4 != null
                                          ? _dateFormat.format(slice.$4!)
                                          : '시작일',
                                    ),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                  ),
                                  child: Text('~'),
                                ),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _pickDate(isStart: false),
                                    child: Text(
                                      slice.$5 != null
                                          ? _dateFormat.format(slice.$5!)
                                          : '종료일',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text('근무 시간', style: textTheme.titleSmall),
                            const SizedBox(height: AppSpacing.xxs),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _pickTime(isStart: true),
                                    child: Text(slice.$6),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                  ),
                                  child: Text('~'),
                                ),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _pickTime(isStart: false),
                                    child: Text(slice.$7),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  JobRegisterSection(
                    number: '03',
                    title: '준비물 및 상세내용',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('요청 장비', style: textTheme.titleSmall),
                        const SizedBox(height: AppSpacing.xs),
                        Consumer(
                          builder: (context, ref, _) {
                            final trade = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.tradeName,
                              ),
                            );
                            final selected = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.equipmentSelected,
                              ),
                            );
                            final notifier = ref.read(
                              jobRegistrationProvider.notifier,
                            );
                            // 18개 공종별 1줄 컷 추천 준비물 3개 (2026-12-19 팀장 확정).
                            final tradeChips = Mocks.registerEquipmentForTrade(
                              trade,
                            );
                            // 추천 칩(공종별 3개 + 공통 1개)에 없는 준비물 — 기존 공고의
                            // 준비물(실리콘건, 도배칼 · 솔 등)을 그대로 보여 주고 고치고 뺍니다
                            // (2026-12-19 조민2 검수 2).
                            final recommended = {
                              Mocks.commonEquipmentChip,
                              ...tradeChips,
                            };
                            final custom =
                                selected
                                    .where((e) => !recommended.contains(e))
                                    .toList()
                                  ..sort();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 공종별 추천 3개 — 360px 폰 폭에서도 절대 2줄로 넘기지
                                // 않고 1줄 안에 들어가게 FittedBox로 한 줄을 고정합니다.
                                if (tradeChips.isEmpty)
                                  Text(
                                    '02 모집 요건에서 공종을 고르면 그 공종의 추천 준비물 3개가 여기에 나옵니다.',
                                    key: const Key('job-equipment-trade-hint'),
                                    style: textTheme.labelSmall!.copyWith(
                                      color: AppColors.textTertiary,
                                    ),
                                  )
                                else
                                  SizedBox(
                                    key: const Key('job-equipment-trade-row'),
                                    width: double.infinity,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (
                                            var i = 0;
                                            i < tradeChips.length;
                                            i++
                                          ) ...[
                                            if (i > 0)
                                              const SizedBox(
                                                width: AppSpacing.xs,
                                              ),
                                            RegisterSelectChip(
                                              key: Key(
                                                'job-equipment-trade-${tradeChips[i]}',
                                              ),
                                              label: tradeChips[i],
                                              selected: selected.contains(
                                                tradeChips[i],
                                              ),
                                              onSelected: (_) =>
                                                  notifier.toggleEquipment(
                                                    tradeChips[i],
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: AppSpacing.xs),
                                // 전 공종 공통 — 별도 단독 1줄로 고정 배치.
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: RegisterSelectChip(
                                    key: const Key('job-equipment-common-chip'),
                                    label: Mocks.commonEquipmentChip,
                                    selected: selected.contains(
                                      Mocks.commonEquipmentChip,
                                    ),
                                    onSelected: (_) => notifier.toggleEquipment(
                                      Mocks.commonEquipmentChip,
                                    ),
                                  ),
                                ),
                                if (custom.isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    '기존 준비물',
                                    style: textTheme.labelSmall!.copyWith(
                                      color: AppColors.textTertiary,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: AppSpacing.xs,
                                    children: [
                                      for (final item in custom)
                                        RegisterSelectChip(
                                          key: Key(
                                            'job-equipment-custom-$item',
                                          ),
                                          label: '$item ✕',
                                          selected: true,
                                          onSelected: (_) =>
                                              notifier.removeEquipment(item),
                                        ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.xs),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        key: const Key(
                                          'job-equipment-custom-input',
                                        ),
                                        controller: _equipmentController,
                                        decoration: const InputDecoration(
                                          labelText: '준비물 직접 입력',
                                          hintText: '예) 실리콘건, 도배칼',
                                        ),
                                        onSubmitted: (_) =>
                                            _addCustomEquipment(),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    OutlinedButton(
                                      key: const Key(
                                        'job-equipment-custom-add',
                                      ),
                                      onPressed: _addCustomEquipment,
                                      child: const Text('추가'),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text('현장 안내', style: textTheme.titleSmall),
                        const SizedBox(height: AppSpacing.xxs),
                        Consumer(
                          builder: (context, ref, _) {
                            final parking = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.parkingAvailable,
                              ),
                            );
                            final notifier = ref.read(
                              jobRegistrationProvider.notifier,
                            );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    // 주차 가능 — 누를 때마다 가능/불가가 확실히 바뀝니다 (검수 30)
                                    RegisterSelectChip(
                                      key: const Key('job-parking-chip'),
                                      label: parking == true
                                          ? '주차 가능'
                                          : '주차 불가',
                                      selected: parking == true,
                                      onSelected: (_) => notifier.setParking(
                                        parking == true ? false : true,
                                      ),
                                    ),
                                    // 식사 제공 — 고르는 옵션 없이 **무조건 제공** (검수 28)
                                    Container(
                                      key: const Key('job-meal-fixed'),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: AppSpacing.xs,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.goldSoft,
                                        borderRadius: AppRadii.borderPill,
                                        border: Border.all(
                                          color: AppColors.gold,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.restaurant_rounded,
                                            size: AppSpacing.iconSm,
                                            color: AppColors.gold,
                                          ),
                                          const SizedBox(width: AppSpacing.xxs),
                                          Text(
                                            '식사 제공 (기본)',
                                            style: textTheme.labelMedium!
                                                .copyWith(
                                                  color: AppColors.gold,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (parking != null)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: AppSpacing.xxs,
                                    ),
                                    child: Text(
                                      parking
                                          ? '공고에 "주차 가능"으로 표시됩니다.'
                                          : '공고에 "주차 불가"로 표시됩니다.',
                                      style: textTheme.labelSmall!.copyWith(
                                        color: AppColors.textTertiary,
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextField(
                          key: const Key('job-description'),
                          controller: _descriptionController,
                          maxLines: 3,
                          // 전화번호 패턴이 감지되면 **입력 자체를 막습니다** (검수 29)
                          inputFormatters: [
                            PhoneBlockingFormatter(
                              onBlocked: () {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      '현장 설명에는 전화번호를 적을 수 없습니다. '
                                      '연락은 체결 후 자동으로 교환됩니다.',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                          decoration: const InputDecoration(
                            labelText: '현장 설명 / 조건',
                            hintText: '예) 엘리베이터 없음, 3층 자재 운반 필요. 집합 장소는 현장 입구.',
                          ),
                          onChanged: (v) => ref
                              .read(jobRegistrationProvider.notifier)
                              .setDescription(v),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '※ 전화번호등 연락처 기재는 할 수 없으며 이용이 제한될 수 있습니다. '
                          '(번호가 감지되면 입력·저장이 막힙니다)',
                          style: textTheme.bodySmall,
                        ),
                        Consumer(
                          builder: (context, ref, _) {
                            final hasPhone = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.descriptionHasPhone,
                              ),
                            );
                            if (!hasPhone) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.xxs,
                              ),
                              child: Text(
                                PhoneGuard.warningMessage,
                                style: textTheme.bodySmall!.copyWith(
                                  color: AppColors.warning,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  JobRegisterSection(
                    number: '04',
                    title: '노무비 지급 방식',
                    child: Consumer(
                      builder: (context, ref, _) {
                        final selected = ref.watch(
                          jobRegistrationProvider.select(
                            (s) => s.paymentMethods,
                          ),
                        );
                        final notifier = ref.read(
                          jobRegistrationProvider.notifier,
                        );
                        return Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: Mocks.registerPaymentOptions
                              .map(
                                (p) => RegisterSelectChip(
                                  label: p,
                                  selected: selected.contains(p),
                                  onSelected: (_) => notifier.selectPayment(p),
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
                  ),
                  JobRegisterSection(
                    number: '05',
                    title: '구인자 정보',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const Key('job-employer-name'),
                          controller: _employerNameController,
                          decoration: const InputDecoration(labelText: '이름'),
                          onChanged: (v) => ref
                              .read(jobRegistrationProvider.notifier)
                              .setEmployerName(v),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Consumer(
                          builder: (context, ref, _) {
                            final phone = ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.employerPhone,
                              ),
                            );
                            final invalid =
                                phone.trim().isNotEmpty &&
                                !PhoneNumber.isValid(phone);
                            return TextField(
                              key: const Key('job-employer-phone'),
                              controller: _employerPhoneController,
                              decoration: InputDecoration(
                                labelText: '연락처',
                                hintText: PhoneNumber.hint,
                                errorText: invalid
                                    ? PhoneNumber.invalidMessage
                                    : null,
                              ),
                              keyboardType: TextInputType.phone,
                              inputFormatters: PhoneNumber.formatters,
                              onChanged: (v) => ref
                                  .read(jobRegistrationProvider.notifier)
                                  .setEmployerPhone(v),
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '※ 계약 체결 확정 즉시 구인자의 이름과 전화번호가 상호간에 교환됩니다.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
            Consumer(
              builder: (context, ref, _) {
                final summary = ref.watch(
                  jobRegistrationProvider.select(
                    (s) => (
                      s.summaryRecruitLabel,
                      s.estimatedTotalWon,
                      s.workDays,
                      s.canSubmit,
                      s.missingLabels,
                      s.selectedSlots.length,
                    ),
                  ),
                );
                return Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                      top: BorderSide(color: Theme.of(context).dividerColor),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${summary.$1} | '
                        '예상총액 ${_wageFormat.format(summary.$2)}원 | '
                        '근무 ${summary.$3}일',
                        style: textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                      // 복수 등급을 열어 두었을 때만 — 예상총액이 어느 일당 기준인지
                      // 짧게 알려 줍니다 (2026-12-19 재검수 P3).
                      if (summary.$6 > 1)
                        Padding(
                          padding: const EdgeInsets.only(
                            top: AppSpacing.hairline,
                          ),
                          child: Text(
                            '선택한 등급 중 최고 일당 기준',
                            key: const Key('register-total-wage-note'),
                            style: textTheme.labelSmall!.copyWith(
                              color: AppColors.textTertiary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      if (summary.$5.isNotEmpty)
                        Container(
                          key: const Key('register-missing-list'),
                          margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.12),
                            borderRadius: AppRadii.borderSm,
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: AppSpacing.iconMd,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: AppSpacing.xxs),
                              Expanded(
                                child: Text(
                                  '필수 항목을 채워 주세요: '
                                  '${summary.$5.join(' · ')}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.warning,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ElevatedButton(
                        onPressed: summary.$4 ? _submit : null,
                        child:
                            ref.watch(
                              jobRegistrationProvider.select(
                                (s) => s.isEditing,
                              ),
                            )
                            ? const Text('수정 저장')
                            : const Text('구인 공고 등록하기'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 01 현장 선택 — `[새 현장 입력] | [기존 현장 불러오기]` 두 버튼 중 하나
/// (2026-12-19 찬우 님 확정: 드롭다운 혼재 방식을 없애고 두 버튼으로 분리).
class _SiteModeButton extends StatelessWidget {
  const _SiteModeButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final fg = selected ? AppColors.textOnGold : AppColors.textSecondary;
    return Material(
      color: selected ? AppColors.gold : AppColors.chipBackground,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderMd,
        side: BorderSide(color: selected ? AppColors.gold : AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: AppSpacing.iconSm, color: fg),
              const SizedBox(width: AppSpacing.xxs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium!.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 공고 prefill(공고 수정·복제·최근 공고)에 맞는 **저장 현장**을 찾습니다
/// (2026-12-19 재검수 — `청담 빌라 전기`까지 빠짐없이 `기존 현장 불러오기`로 자동 연결).
///
/// ① 현장 id(projectId·siteId) 일치 → ② 현장명 + 기본 주소 일치 →
/// ③ 현장명 일치. 옛 저장 현장은 주소가 비어 있을 수 있어 마지막에 이름으로 잇습니다.
EmployerSiteMock? matchSavedSiteForPrefill(
  JobPrefillData prefill,
  List<EmployerSiteMock> sites,
) {
  if (prefill.siteId.isNotEmpty) {
    for (final s in sites) {
      if (s.id == prefill.siteId) return s;
    }
  }
  final name = prefill.siteName.trim();
  final address = prefill.addressDetail.trim();
  if (name.isNotEmpty && address.isNotEmpty) {
    for (final s in sites) {
      if (s.siteName.trim() == name && s.address.trim() == address) return s;
    }
  }
  if (name.isNotEmpty) {
    for (final s in sites) {
      if (s.siteName.trim() == name) return s;
    }
  }
  return null;
}
