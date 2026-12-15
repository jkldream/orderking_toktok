import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/config/env.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // .env 가 없거나 비어 있어도 앱이 뜨게 합니다. (설정 없음 = 목업 모드)
  // flutter_dotenv 는 빈 파일에 예외를 던지므로, 그때는 빈 설정으로 시작합니다.
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    dotenv.testLoad(fileInput: '');
  }

  // 인증 부분 주석 처리함.

  if (Env.isConfigured) {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
    );
  }

  runApp(const ProviderScope(child: OrderKingApp()));
}
