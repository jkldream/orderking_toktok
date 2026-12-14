import 'package:flutter/material.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/contacts/presentation/contacts_ledger_page.dart';

/// 기술자 인맥 — 내가 팀장으로서 부르거나 함께 일한 기술자·팀원 장부.
///
/// 업체 장부와 같은 화면([ContactsLedgerPage])을 쓰고 데이터만 다릅니다.
/// 업체는 인맥으로 저장하지 않습니다. 업체와의 이력은 계약·스케줄 기록에만 남습니다.
class WorkerContactsPage extends StatelessWidget {
  const WorkerContactsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ContactsLedgerPage(
      contacts: Mocks.workerContacts,
      note: '내가 부르거나 함께 일한 기술자·팀원만 저장합니다.',
    );
  }
}
