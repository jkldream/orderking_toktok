import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/admin/application/admin_aggregate.dart';
import 'package:order_king/features/admin/application/admin_map_provider.dart';

/// 관리자 지도 — OpenStreetMap 무료 타일 위에 지역별 핀.
///
/// - 핀 안의 숫자: 그 지역 **구인공고 수** (지역에 일감이 몰리는지 한눈에)
/// - 핀 크기도 건수에 따라 조금씩 커집니다.
/// - 핀을 누르면 지역 요약 시트가 열립니다. ([onRegionTap])
///
/// 타일은 API 키가 필요 없는 OpenStreetMap을 씁니다.
/// OSM 약관에 따라 앱 식별자를 붙이고(userAgentPackageName),
/// 화면에 "© OpenStreetMap" 출처를 표시합니다.
class AdminMapSection extends ConsumerWidget {
  const AdminMapSection({
    super.key,
    required this.rows,
    required this.onRegionTap,
  });

  final List<AdminRegionAggregate> rows;
  final ValueChanged<AdminRegionAggregate> onRegionTap;

  /// 수도권 남부(화성·수원·오산·평택)와 서울 강남이 한 화면에 들어오는 중심
  static const _initialCenter = LatLng(37.25, 127.01);
  static const _initialZoom = 9.0;

  /// OSM 타일 요청에 붙이는 앱 식별자
  static const _userAgentPackageName = 'kr.co.orderking.app';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tilesEnabled = ref.watch(adminMapTilesEnabledProvider);

    return ClipRRect(
      borderRadius: AppRadii.borderMd,
      child: SizedBox(
        height: 300,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: _initialCenter,
                initialZoom: _initialZoom,
                minZoom: 6.5,
                maxZoom: 16,
                backgroundColor: AppColors.navyElevated,
                // 타일이 없는 자리에 격자선을 그리지 않습니다.
                backgroundGridOptions: null,
                interactionOptions: InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                if (tilesEnabled)
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: _userAgentPackageName,
                    maxZoom: 19,
                  ),
                MarkerLayer(
                  markers: [
                    for (final row in rows)
                      Marker(
                        point: LatLng(
                          row.region.latitude,
                          row.region.longitude,
                        ),
                        width: 74,
                        height: 56,
                        child: _RegionPin(
                          row: row,
                          onTap: () => onRegionTap(row),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            Positioned(
              right: 6,
              bottom: 6,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxs,
                  vertical: AppSpacing.hairline,
                ),
                decoration: BoxDecoration(
                  color: AppColors.navySurface.withValues(alpha: 0.82),
                  borderRadius: AppRadii.borderXs,
                ),
                child: Text(
                  '© OpenStreetMap',
                  style: Theme.of(context).textTheme.labelSmall!.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegionPin extends StatelessWidget {
  const _RegionPin({required this.row, required this.onTap});

  final AdminRegionAggregate row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final count = row.jobCount;
    final hasJobs = count > 0;
    // 건수가 많을수록 핀을 조금 크게 — 1건 30dp, 5건 이상 42dp
    final size = (30.0 + count * 2.5).clamp(30.0, 42.0);

    return GestureDetector(
      key: Key('admin-pin-${row.region.code}'),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: hasJobs ? AppColors.gold : AppColors.navyOverlay,
              shape: BoxShape.circle,
              border: Border.all(
                color: hasJobs ? AppColors.textOnGold : AppColors.textTertiary,
                width: 1.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              '$count',
              style: textTheme.labelMedium!.copyWith(
                color: hasJobs ? AppColors.textOnGold : AppColors.textPrimary,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.hairline),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xxs,
              vertical: AppSpacing.hairline,
            ),
            decoration: BoxDecoration(
              color: AppColors.navySurface.withValues(alpha: 0.88),
              borderRadius: AppRadii.borderPill,
            ),
            child: Text(
              row.region.shortName,
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
