// Uçtan uca entegrasyon testi: gerçek Supabase backend'ine karşı çalışır
// (mock yoktur). Faz 0-5'i tek bir akışta doğrular: RLS izolasyonu, admin
// CRUD, şoför "bindi" akışı ve raporlama.
//
// Tasarım notları:
// - Her çalıştırmada benzersiz (zaman damgalı) bir öğrenci/rota adı
//   oluşturulur ki test tekrar tekrar çalıştırılabilsin ve eski test
//   verileriyle çakışmasın. Test sonunda oluşturduğu veriyi kendisi siler.
// - "attendance_logs'a doğru kayıt gittiği" doğrudan veritabanı sorgusuyla
//   değil, admin panelindeki Raporlar ekranı üzerinden doğrulanıyor — bu
//   hem gerçek bir uçtan uca kontrol hem de service_role gibi bir sırrın
//   test koduna (ve web derlemesine) hiç girmemesini sağlıyor.
// - TabBar sekmelerine koordinat tabanlı tap() yerine TabController
//   doğrudan sürülüyor: Windows masaüstünde TabBar'a tap() bazen gerçek
//   widget'ı ıskalıyordu (hit-test uyuşmazlığı) — TabController.animateTo
//   bunu tamamen ortadan kaldırıyor.
//
// Çalıştırma: flutter test integration_test/app_test.dart -d windows
// (Not: integration_test paketi şu an web hedefini desteklemiyor —
// "Web devices are not supported for integration tests yet." Web'de
// çalıştırmak için flutter_driver + chromedriver kurulumu gerekir.)

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:servis_app/main.dart' as app;

const _password = 'Test1234!';
const _tabLabels = ['Öğrenciler', 'Rotalar', 'Raporlar'];

Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 250));
  }
  fail('Zaman aşımı: $finder bulunamadı (${timeout.inSeconds}sn).');
}

Future<void> pumpUntilAnyFound(
  WidgetTester tester,
  List<Finder> finders, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    for (final f in finders) {
      if (f.evaluate().isNotEmpty) return;
    }
    await tester.pump(const Duration(milliseconds: 250));
  }
  fail('Zaman aşımı: $finders içinden hiçbiri bulunamadı (${timeout.inSeconds}sn).');
}

Future<void> pumpUntilGone(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (finder.evaluate().isEmpty) return;
    await tester.pump(const Duration(milliseconds: 250));
  }
  fail('Zaman aşımı: $finder hâlâ mevcut (${timeout.inSeconds}sn).');
}

Future<void> login(WidgetTester tester, String email, String password) async {
  await pumpUntilAnyFound(
    tester,
    [find.text('Giriş Yap'), find.text('Yönetim Paneli'), find.text('Rotalarım')],
    timeout: const Duration(seconds: 25),
  );
  if (find.text('Giriş Yap').evaluate().isEmpty) {
    // Önceki bir test çalıştırmasından kalıcı bir oturum olabilir; önce çıkış yap.
    await logout(tester);
  }
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.tap(find.widgetWithText(FilledButton, 'Giriş Yap'));
  await pumpUntilAnyFound(
    tester,
    [find.text('Yönetim Paneli'), find.text('Rotalarım')],
    timeout: const Duration(seconds: 20),
  );
}

Future<void> logout(WidgetTester tester) async {
  await tester.tap(find.text('Çıkış Yap'));
  await pumpUntilFound(tester, find.text('Giriş Yap'));
}

Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back));
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );
}

// Koordinat tabanlı tap() yerine TabController'ı doğrudan sürüyoruz —
// Windows masaüstünde TabBar'ın kendi Tab widget'larına tap() bazen
// hit-test dışı kalıyordu (ekran koordinatı doğru olsa bile).
Future<void> tapTab(WidgetTester tester, String label) async {
  final index = _tabLabels.indexOf(label);
  final controller = DefaultTabController.of(tester.element(find.byType(TabBar)));
  controller.animateTo(index);
  // controller.index animateTo() çağrılır çağrılmaz hemen güncelleniyor
  // (animasyon bitmeden), o yüzden onu beklemek işe yaramıyor — TabBarView'ın
  // (PageView) geçiş animasyonunun gerçekten tamamlanmasını bekliyoruz.
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Faz 0-5 uçtan uca: RLS izolasyonu + CRUD + şoför akışı + raporlama',
    (tester) async {
      final unique = DateTime.now().millisecondsSinceEpoch;
      final studentName = 'IntegTest-$unique Ogrenci';
      final routeName = 'IntegTest-$unique Rota';

      app.main();

      // ---- 1) admin.a: öğrenci + rota oluştur, şoför ata ----
      await login(tester, 'admin.a@example.com', _password);
      expect(find.text('Yönetim Paneli'), findsOneWidget);

      await tester.tap(find.text('Öğrenci Ekle'));
      await pumpUntilFound(tester, find.text('Ad Soyad *'));
      await tester.enterText(find.byType(TextFormField).at(0), studentName);
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      // Not: find.text() TextFormField'ın hâlâ kapanmakta olan EditableText'i
      // ile de eşleşebiliyor; bu yüzden liste öğeleri için özellikle
      // ListTile/CheckboxListTile içeren eşleşmeyi arıyoruz.
      final studentTile = find.widgetWithText(ListTile, studentName);
      await pumpUntilFound(tester, studentTile, timeout: const Duration(seconds: 15));
      expect(studentTile, findsOneWidget);

      await tapTab(tester, 'Rotalar');
      await tester.tap(find.text('Rota Oluştur'));
      await pumpUntilFound(tester, find.byType(TextFormField));
      await tester.enterText(find.byType(TextFormField).first, routeName);
      await tester.tap(find.widgetWithText(FilledButton, 'Oluştur'));
      final routeTile = find.widgetWithText(ListTile, routeName);
      await pumpUntilFound(tester, routeTile, timeout: const Duration(seconds: 15));
      expect(routeTile, findsOneWidget);

      await tester.tap(routeTile);
      await pumpUntilFound(tester, find.text('Şoför Ata'));

      await tester.tap(find.byType(DropdownButtonFormField<String?>));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Ahmet Şoför').last);
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('Öğrenci Ekle'));
      final studentInSheet = find.widgetWithText(ListTile, studentName);
      await pumpUntilFound(tester, studentInSheet, timeout: const Duration(seconds: 15));
      // DraggableScrollableSheet açılış animasyonu tam oturana kadar bekle —
      // aksi halde hesaplanan tıklama koordinatı henüz ekran dışında olabiliyor.
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 10),
      );
      await tester.tap(studentInSheet);
      // Sepet kapanıp durak eklenene kadar kısa bir tampon.
      await tester.pump(const Duration(seconds: 1));
      await pumpUntilFound(tester, find.widgetWithText(ListTile, studentName), timeout: const Duration(seconds: 15));

      // Rota detayından admin paneline geri dön (Çıkış Yap butonu orada yok).
      await goBack(tester);

      // ---- 2) admin.b: admin.a'nın verisini GÖRMEMELİ (RLS) ----
      await logout(tester);
      await login(tester, 'admin.b@example.com', _password);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(studentName), findsNothing);
      await tapTab(tester, 'Rotalar');
      expect(find.text(routeName), findsNothing);

      // ---- 3) sofor.a: atanmış rotayı gör, öğrenciyi bindi işaretle ----
      await logout(tester);
      await login(tester, 'sofor.a@example.com', _password);
      expect(find.text('Rotalarım'), findsOneWidget);
      final driverRouteTile = find.widgetWithText(ListTile, routeName);
      await pumpUntilFound(tester, driverRouteTile, timeout: const Duration(seconds: 15));
      await tester.tap(driverRouteTile);
      final stopCheckbox = find.widgetWithText(CheckboxListTile, studentName);
      await pumpUntilFound(tester, stopCheckbox, timeout: const Duration(seconds: 15));

      await tester.tap(stopCheckbox);
      // Rotada tek durak olduğu için işaretlenince "tamamlandı" banner'ı çıkmalı
      // — bu, attendance_logs'a yazmanın (ve UI'ın bunu okumasının) dolaylı kanıtı.
      await pumpUntilFound(
        tester,
        find.text('Rota tamamlandı — tüm öğrenciler bindi.'),
        timeout: const Duration(seconds: 15),
      );
      expect(find.text('Rota tamamlandı — tüm öğrenciler bindi.'), findsOneWidget);

      // Rota ekranından "Rotalarım"a geri dön (Çıkış Yap butonu orada yok).
      await goBack(tester);

      // ---- 4) sofor.b: hiçbir şey görmemeli ----
      await logout(tester);
      await login(tester, 'sofor.b@example.com', _password);
      expect(find.text('Rotalarım'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text(routeName), findsNothing);

      // ---- 5) admin.a: Raporlar'da bindi kaydını görmeli ----
      await logout(tester);
      await login(tester, 'admin.a@example.com', _password);
      await tapTab(tester, 'Raporlar');
      // Not: öğrenci adı hem günlük bindi tablosunda hem de "Son 30 Gün
      // Devamsızlık Özeti" tablosunda (0 devamsız gün ile) göründüğü için
      // findsWidgets kullanıyoruz.
      await pumpUntilFound(tester, find.text(studentName), timeout: const Duration(seconds: 15));
      expect(find.text(studentName), findsWidgets);

      // ---- Temizlik: test verisini sil ----
      await tapTab(tester, 'Rotalar');
      final deleteRouteIcon = find.descendant(
        of: find.widgetWithText(ListTile, routeName),
        matching: find.byIcon(Icons.delete),
      );
      await tester.tap(deleteRouteIcon);
      await pumpUntilFound(tester, find.widgetWithText(FilledButton, 'Sil'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await pumpUntilGone(tester, find.text(routeName), timeout: const Duration(seconds: 15));

      await tapTab(tester, 'Öğrenciler');
      final deleteStudentIcon = find.descendant(
        of: find.widgetWithText(ListTile, studentName),
        matching: find.byIcon(Icons.delete),
      );
      await tester.tap(deleteStudentIcon);
      await pumpUntilFound(tester, find.widgetWithText(FilledButton, 'Sil'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await pumpUntilGone(tester, find.text(studentName), timeout: const Duration(seconds: 15));

      // ---- 6) admin.b: Raporlar'da da hiçbir şey görmemeli ----
      await logout(tester);
      await login(tester, 'admin.b@example.com', _password);
      await tapTab(tester, 'Raporlar');
      expect(find.text(studentName), findsNothing);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
