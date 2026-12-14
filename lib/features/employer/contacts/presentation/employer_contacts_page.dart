import 'package:flutter/material.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/contacts/presentation/contacts_ledger_page.dart';

/// 업체 인맥 — 함께 일한 기술자를 등급(A/B/C)으로 저장해 둔 장부.
/// 등급을 고르는 순간이 곧 평가이고, 그 분포가 기술자 점수가 됩니다.
///
/// 화면은 기술자 모드와 같은 [ContactsLedgerPage]를 쓰고, 데이터만 다릅니다.
class EmployerContactsPage extends StatelessWidget {
  const EmployerContactsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ContactsLedgerPage(contacts: Mocks.directory);
  }
}
