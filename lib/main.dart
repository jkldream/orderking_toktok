import 'package:flutter/material.dart';

void main() => runApp(const OrderKingApp());

// ── 색 ────────────────────────────────────────────────────────────────
const kBg = Color(0xFFF7F7F5);
const kInk = Color(0xFF1E1E1E);
const kSub = Color(0xFF8A8A8A);
const kLine = Color(0xFFE6E6E2);

// 현장별 파스텔 (막대 + 아코디언 띠 색을 같게 쓴다)
const kSiteColors = <Color>[
  Color(0xFFBFD8F2), // 하늘
  Color(0xFFC9E5C6), // 연두
  Color(0xFFF6D3B4), // 살구
  Color(0xFFE3D2F0), // 라일락
  Color(0xFFF4C7C3), // 분홍
  Color(0xFFBFE0DB), // 민트
  Color(0xFFEFE2B2), // 버터
  Color(0xFFD5D3EA), // 회보라
  Color(0xFFE8D3C4), // 베이지
  Color(0xFFCFE2D8), // 세이지
];

enum PayStatus { done, pending, noPay }

class Job {
  final String site;
  final String process; // 공정
  final int startDay; // 1-based day in month
  final int endDay;
  final int dailyWage;
  final String address;
  final String manager;
  final String phone;
  final PayStatus pay;
  final double poom; // 품수
  Job({
    required this.site,
    required this.process,
    required this.startDay,
    required this.endDay,
    required this.dailyWage,
    required this.address,
    required this.manager,
    required this.phone,
    required this.pay,
    this.poom = 1.0,
  });
}

// 데모 데이터 (2026년 12월)
final List<Job> demoJobs = [
  Job(
    site: '강남 신축',
    process: '목공',
    startDay: 2,
    endDay: 4,
    dailyWage: 280000,
    address: '서울 강남구 역삼동 123-4',
    manager: '김반장',
    phone: '010-2832-2404',
    pay: PayStatus.done,
  ),
  Job(
    site: '동탄 아파트',
    process: '문틀·중문',
    startDay: 8,
    endDay: 10,
    dailyWage: 260000,
    address: '화성시 동탄대로 12',
    manager: '박팀장',
    phone: '010-3456-7890',
    pay: PayStatus.pending,
  ),
  Job(
    site: '봉담 상가',
    process: '목공',
    startDay: 14,
    endDay: 15,
    dailyWage: 270000,
    address: '화성시 봉담읍 와우리 55',
    manager: '이사장',
    phone: '010-2222-3333',
    pay: PayStatus.pending,
  ),
  Job(
    site: '수원 사무실',
    process: '집기',
    startDay: 22,
    endDay: 22,
    dailyWage: 250000,
    address: '수원시 팔달구 인계동 8',
    manager: '최반장',
    phone: '010-7777-8888',
    pay: PayStatus.pending,
    poom: 0.5,
  ),
  Job(
    site: '오산 현장',
    process: '목공',
    startDay: 25,
    endDay: 27,
    dailyWage: 280000,
    address: '오산시 원동 17',
    manager: '정반장',
    phone: '010-1111-2222',
    pay: PayStatus.pending,
  ),
];

class OrderKingApp extends StatelessWidget {
  const OrderKingApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '오더킹',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: kBg,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3285FF)),
        fontFamily: 'Roboto',
      ),
      home: const SchedulePage(),
    );
  }
}

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});
  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  final int year = 2026;
  final int month = 12;
  bool employerMode = false;
  int? openJob;

  int get daysInMonth => DateTime(year, month + 1, 0).day;

  // 월요일 시작 요일 인덱스 (월=0)
  int get leadBlanks {
    final first = DateTime(year, month, 1).weekday; // 월=1 … 일=7
    return first - 1;
  }

  List<Job> get jobs => demoJobs;

  Color colorOf(Job job) => kSiteColors[demoJobs.indexOf(job) % kSiteColors.length];

  int get confirmedSum => jobs
      .where((j) => j.pay == PayStatus.done)
      .fold(0, (s, j) => s + (j.dailyWage * j.poom).round());

  int get expectedSum => jobs
      .where((j) => j.pay != PayStatus.done)
      .fold(0, (s, j) => s + (j.dailyWage * j.poom).round());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            header(),
            const SizedBox(height: 16),
            monthBar(),
            const SizedBox(height: 12),
            weekdayRow(),
            const SizedBox(height: 6),
            ...calendarWeeks(),
            const SizedBox(height: 20),
            summaryCards(),
            const SizedBox(height: 20),
            sectionTitle('현장별 상세'),
            const SizedBox(height: 8),
            ...jobs.map(accordion),
          ],
        ),
      ),
    );
  }

  Widget header() {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xFF0DBA5E),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.grid_view_rounded, size: 18, color: Colors.white),
        ),
        const SizedBox(width: 10),
        const Text('오더킹',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w700, color: kInk)),
        const Spacer(),
        _modeToggle(),
      ],
    );
  }

  Widget _modeToggle() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDEA),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          _modeChip('기술자', !employerMode),
          _modeChip('업체', employerMode),
        ],
      ),
    );
  }

  Widget _modeChip(String label, bool on) {
    return GestureDetector(
      onTap: () => setState(() => employerMode = label == '업체'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: on ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          boxShadow: on
              ? const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            color: on ? kInk : kSub,
          ),
        ),
      ),
    );
  }

  Widget monthBar() {
    return Row(
      children: [
        const Text('2026년 12월',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: kInk)),
        const Spacer(),
        Text('${jobs.length}개 현장',
            style: const TextStyle(fontSize: 13, color: kSub)),
      ],
    );
  }

  Widget weekdayRow() {
    const names = ['월', '화', '수', '목', '금', '토', '일'];
    return Row(
      children: List.generate(7, (i) {
        final weekend = i >= 5;
        return Expanded(
          child: Center(
            child: Text(
              names[i],
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: weekend ? const Color(0xFFB9B9B4) : kSub,
              ),
            ),
          ),
        );
      }),
    );
  }

  List<Widget> calendarWeeks() {
    final total = leadBlanks + daysInMonth;
    final weeks = (total / 7).ceil();
    final out = <Widget>[];
    for (var w = 0; w < weeks; w++) {
      final weekStartDay = w * 7 - leadBlanks + 1; // 이 주의 1일 기준 day 번호
      out.add(weekRow(w, weekStartDay));
    }
    return out;
  }

  Widget weekRow(int weekIndex, int weekStartDay) {
    // 이 주에 걸치고, 하루 이상 겹치는 현장을 레인으로 배치
    final weekEndDay = weekStartDay + 6;
    final spanning = jobs.where((j) => j.startDay <= weekEndDay && j.endDay >= weekStartDay).toList();
    final lanes = <List<Job>>[];
    for (final job in spanning) {
      var placed = false;
      for (final lane in lanes) {
        if (lane.every((j) => j.endDay < job.startDay || j.startDay > job.endDay)) {
          lane.add(job);
          placed = true;
          break;
        }
      }
      if (!placed) lanes.add([job]);
    }
    final laneCount = lanes.isEmpty ? 0 : lanes.length;
    final barHeight = 22.0;
    final cellBase = 54.0;
    final weekHeight = cellBase + laneCount * (barHeight + 3);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      height: weekHeight,
      child: Stack(
        children: [
          // 날짜 칸
          Row(
            children: List.generate(7, (i) {
              final day = weekStartDay + i;
              final inMonth = day >= 1 && day <= daysInMonth;
              final isToday = inMonth && day == 14;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: isToday
                            ? const BoxDecoration(color: Color(0xFF1E1E1E), shape: BoxShape.circle)
                            : null,
                        child: Text(
                          inMonth ? '$day' : '',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                            color: isToday
                                ? Colors.white
                                : (i >= 5 ? const Color(0xFF9A9A95) : kInk),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
          // 이어진 막대
          ...List.generate(lanes.length, (laneIndex) {
            return Positioned(
              top: cellBase - 12 + laneIndex * (barHeight + 3),
              left: 0,
              right: 0,
              child: LayoutBuilder(builder: (context, c) {
                final dayW = c.maxWidth / 7;
                return Stack(
                  children: lanes[laneIndex].map((job) {
                    final s = (job.startDay < weekStartDay ? weekStartDay : job.startDay);
                    final e = (job.endDay > weekEndDay ? weekEndDay : job.endDay);
                    final left = (s - weekStartDay) * dayW + 2;
                    final width = (e - s + 1) * dayW - 4;
                    return Positioned(
                      left: left,
                      width: width,
                      child: GestureDetector(
                        onTap: () => setState(() {
                          openJob = openJob == demoJobs.indexOf(job) ? null : demoJobs.indexOf(job);
                        }),
                        child: Container(
                          height: barHeight,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          alignment: Alignment.centerLeft,
                          decoration: BoxDecoration(
                            color: colorOf(job),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            job.site,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF2C2C2C),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              }),
            );
          }),
        ],
      ),
    );
  }

  Widget summaryCards() {
    return Row(
      children: [
        Expanded(
          child: _sumCard('입금 확인 완료', confirmedSum, const Color(0xFF0DBA5E)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _sumCard('체결 예정', expectedSum, const Color(0xFF3285FF)),
        ),
      ],
    );
  }

  Widget _sumCard(String label, int amount, Color accent) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontSize: 12, color: kSub)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _won(amount),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: kInk),
          ),
        ],
      ),
    );
  }

  Widget sectionTitle(String t) => Text(t,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: kInk));

  Widget accordion(Job job) {
    final idx = demoJobs.indexOf(job);
    final open = openJob == idx;
    final c = colorOf(job);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => openJob = open ? null : idx),
            child: Row(
              children: [
                Container(width: 6, height: 56, color: c),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${job.site} · ${job.process}',
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700, color: kInk)),
                        const SizedBox(height: 3),
                        Text(
                          '${job.startDay}일~${job.endDay}일 · ${_poom(job.poom)}품 · ${_won((job.dailyWage * job.poom).round())}',
                          style: const TextStyle(fontSize: 12, color: kSub),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Icon(open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      size: 20, color: kSub),
                ),
              ],
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 1, color: kLine),
                  const SizedBox(height: 10),
                  _row('현장 주소', job.address),
                  _row('담당자', job.manager),
                  _row('노임', '${_won(job.dailyWage)} / 하루'),
                  _row('입금', job.pay == PayStatus.done ? '확인 완료' : '대기'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {},
                          icon: const Icon(Icons.call_outlined, size: 16),
                          label: const Text('전화 걸기'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: kInk,
                            side: const BorderSide(color: kLine),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {},
                          style: FilledButton.styleFrom(
                            backgroundColor: job.pay == PayStatus.done
                                ? const Color(0xFFEDEDEA)
                                : const Color(0xFF1E1E1E),
                            foregroundColor:
                                job.pay == PayStatus.done ? kSub : Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(job.pay == PayStatus.done ? '입금 확인됨' : '입금 확인',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            crossFadeState: open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68,
            child: Text(label, style: const TextStyle(fontSize: 12, color: kSub)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600, color: kInk)),
          ),
        ],
      ),
    );
  }

  static String _won(int v) {
    final s = v.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${buf.toString()}원';
  }

  static String _poom(double p) => p == p.roundToDouble() ? p.toInt().toString() : p.toString();
}
