// Runs the app's API client and models against a real backend.
// Skipped unless API_URL is set, e.g.:
//   API_URL=http://localhost:3000 ADMIN_EMAIL=admin@example.com ADMIN_PASSWORD=... flutter test test/api_contract_test.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:burj_pm/core/api_client.dart';
import 'package:burj_pm/core/format.dart';
import 'package:burj_pm/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final url = Platform.environment['API_URL'];
  final email = Platform.environment['ADMIN_EMAIL'] ?? 'admin@example.com';
  final password = Platform.environment['ADMIN_PASSWORD'] ?? '';
  final skip = url == null ? 'Set API_URL to run against a live backend' : null;

  late ApiClient api;
  final stamp = DateTime.now().millisecondsSinceEpoch;

  setUpAll(() async {
    if (url == null) return;
    final login = await ApiClient(baseUrl: url).post<Map<String, dynamic>>('/auth/login', {'email': email, 'password': password});
    expect(AppUser.fromJson(login['user']).role, Role.admin);
    api = ApiClient(baseUrl: url, token: login['accessToken']);
  });

  test('full workflow through the app client', () async {
    final settings = Settings(await api.get('/settings'));
    expect(settings.currency.length, 3);

    final sup = AppUser.fromJson(await api.post('/users', {'name': 'Contract Sup', 'email': 'sup$stamp@test.local', 'role': 'SUPERVISOR', 'password': 'Passw0rd!'}));
    final worker = AppUser.fromJson(await api.post('/users', {'name': 'Contract Worker', 'role': 'EMPLOYEE'}));
    expect(worker.email, isNull);

    final client = Client.fromJson(await api.post('/clients', {'companyName': 'Contract Client $stamp', 'trn': '100000000000003'}));
    final created = await api.post<Map<String, dynamic>>('/projects', {
      'name': 'Contract Project', 'clientId': client.id, 'workCategory': 'FENCING', 'workSubCategory': 'CHAINLINK FENCING',
      'supervisorId': sup.id, 'memberIds': [worker.id], 'priority': 'LOW', 'contractValue': 1000,
    });
    final id = created['id'] as String;

    final list = ((await api.get('/projects', query: {'search': 'Contract Project'})) as List).map((j) => Project(j)).toList();
    expect(list.any((p) => p.id == id), isTrue);

    final task = TaskItem(await api.post('/projects/$id/tasks', {'title': 'Install posts', 'assigneeId': worker.id}));
    final updated = TaskItem(await api.patch('/tasks/${task.id}', {'progress': 100}));
    expect(updated.status, TaskStatus.completed);

    await api.post('/projects/$id/status', {'status': 'ONGOING'});
    final report = await api.post<Map<String, dynamic>>('/projects/$id/daily-reports', {'reportDate': apiDate(DateTime.now()), 'workDone': 'Posts installed', 'employeesWorked': 4, 'workingHours': 8});
    final photo = await api.upload('/projects/$id/attachments',
        fileName: 'site.png', bytes: Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]), mimeType: 'image/png', fields: {'category': 'BEFORE_PHOTO', 'dailyReportId': report['id']});
    final att = Attachment(photo);
    expect(att.isImage, isTrue);
    expect((await api.download('/attachments/${att.id}/download')).length, 4);
    final reports = ((await api.get('/projects/$id/daily-reports')) as List).map((j) => DailyReport(j)).toList();
    expect(reports.single.attachments.single.id, att.id);

    await api.post('/projects/$id/purchases', {'purchaseDate': apiDate(DateTime.now()), 'item': 'Mesh', 'amount': 300});
    await api.post('/projects/$id/status', {'status': 'COMPLETED'});

    final detail = Project(await api.get('/projects/$id'));
    expect(detail.status, ProjectStatus.completed);
    expect(detail.closeBlockers, isNotEmpty);
    expect(detail.members.single.id, worker.id);

    final inv = Invoice(await api.post('/invoices', {'projectId': id, 'invoiceNumber': 'CT-$stamp', 'invoiceDate': apiDate(DateTime.now()), 'subtotal': 1000}));
    expect(inv.totalAmount, closeTo(1000 * (1 + settings.vatRate / 100), 0.01));
    final paid = Invoice(await api.post('/invoices/${inv.id}/payments', {'amount': inv.totalAmount, 'paymentDate': apiDate(DateTime.now())}));
    expect(paid.paymentStatus, PaymentStatus.received);

    final fin = await api.get<Map<String, dynamic>>('/projects/$id/finance');
    expect(fin['costs']['material'], 300);
    expect(fin['outstandingAmount'], 0);

    try {
      await api.post('/projects/$id/close', {});
      fail('close should be blocked');
    } on ApiException catch (e) {
      expect(e.statusCode, 400);
      expect(e.details, isNotEmpty);
    }
  }, skip: skip);
}
