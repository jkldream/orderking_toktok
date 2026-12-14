enum AppMode {
  common('공통', 'COMMON'),
  order('업체', 'ORDER'),
  worker('기술자', 'WORKER');

  const AppMode(this.label, this.storageKey);

  final String label;
  final String storageKey;
}

extension AppModeTabs on AppMode {
  List<AppTab> get tabs => switch (this) {
        AppMode.common => const [
            AppTab('구인공고', '/common/jobs'),
            AppTab('기술자 랭킹', '/common/rankings'),
            AppTab('프리미엄', '/common/premium'),
            AppTab('공지&알림', '/common/notifications'),
          ],
        AppMode.order => const [
            AppTab('업체', '/order/schedule'),
            AppTab('구인관리', '/order/manage'),
            AppTab('인맥', '/order/contacts'),
            AppTab('My', '/order/my'),
          ],
        AppMode.worker => const [
            AppTab('기술자', '/worker/dashboard'),
            AppTab('팀', '/worker/team'),
            AppTab('구인구직', '/worker/jobs'),
            AppTab('인맥', '/worker/contacts'),
            AppTab('My', '/worker/my'),
          ],
      };
}

class AppTab {
  const AppTab(this.label, this.path);

  final String label;
  final String path;
}
