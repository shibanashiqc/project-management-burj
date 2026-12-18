import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models.dart';
import 'providers.dart';

typedef Json = Map<String, dynamic>;

List<Json> _list(dynamic v) => (v as List).cast<Json>();

final dashboardProvider = FutureProvider.autoDispose<Json>((ref) => ref.watch(apiProvider).get<Json>('/dashboard'));

typedef ProjectFilter = ({String? status, String? search, String? clientId});

final projectsProvider = FutureProvider.autoDispose.family<List<Project>, ProjectFilter>((ref, f) async {
  final data = await ref.watch(apiProvider).get('/projects', query: {'status': f.status, 'search': f.search, 'clientId': f.clientId});
  return _list(data).map(Project.new).toList();
});

final projectProvider = FutureProvider.autoDispose.family<Project, String>(
    (ref, id) async => Project(await ref.watch(apiProvider).get<Json>('/projects/$id')));

final projectReportProvider = FutureProvider.autoDispose.family<Json, String>(
    (ref, id) => ref.watch(apiProvider).get<Json>('/projects/$id/report'));

final tasksProvider = FutureProvider.autoDispose.family<List<TaskItem>, String>(
    (ref, id) async => _list(await ref.watch(apiProvider).get('/projects/$id/tasks')).map(TaskItem.new).toList());

final reportsProvider = FutureProvider.autoDispose.family<List<DailyReport>, String>(
    (ref, id) async => _list(await ref.watch(apiProvider).get('/projects/$id/daily-reports')).map(DailyReport.new).toList());

final purchasesProvider = FutureProvider.autoDispose.family<List<Purchase>, String>(
    (ref, id) async => _list(await ref.watch(apiProvider).get('/projects/$id/purchases')).map(Purchase.new).toList());

final snagsProvider = FutureProvider.autoDispose.family<List<Snag>, String>(
    (ref, id) async => _list(await ref.watch(apiProvider).get('/projects/$id/snags')).map(Snag.new).toList());

final attachmentsProvider = FutureProvider.autoDispose.family<List<Attachment>, String>(
    (ref, id) async => _list(await ref.watch(apiProvider).get('/projects/$id/attachments')).map(Attachment.new).toList());

final expensesProvider = FutureProvider.autoDispose.family<List<Json>, String>(
    (ref, id) async => _list(await ref.watch(apiProvider).get('/projects/$id/expenses')));

final projectFinanceProvider = FutureProvider.autoDispose.family<Json, String>(
    (ref, id) => ref.watch(apiProvider).get<Json>('/projects/$id/finance'));

typedef InvoiceFilter = ({String? projectId, String? paymentStatus, String? search});

final invoicesProvider = FutureProvider.autoDispose.family<List<Invoice>, InvoiceFilter>((ref, f) async {
  final data = await ref.watch(apiProvider).get('/invoices', query: {'projectId': f.projectId, 'paymentStatus': f.paymentStatus, 'search': f.search});
  return _list(data).map(Invoice.new).toList();
});

final invoiceProvider = FutureProvider.autoDispose.family<Invoice, String>(
    (ref, id) async => Invoice(await ref.watch(apiProvider).get<Json>('/invoices/$id')));

final accountsOverviewProvider = FutureProvider.autoDispose<Json>((ref) => ref.watch(apiProvider).get<Json>('/accounts/overview'));

final clientsProvider = FutureProvider.autoDispose<List<Client>>(
    (ref) async => _list(await ref.watch(apiProvider).get('/clients')).map(Client.fromJson).toList());

final usersProvider = FutureProvider.autoDispose<List<AppUser>>(
    (ref) async => _list(await ref.watch(apiProvider).get('/users')).map(AppUser.fromJson).toList());

final notificationsProvider = FutureProvider.autoDispose<List<AppNotification>>(
    (ref) async => _list(await ref.watch(apiProvider).get('/notifications')).map(AppNotification.new).toList());

/// Unread notification count, refreshed every minute while the app is open.
final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final res = await ref.watch(apiProvider).get<Json>('/notifications/unread-count');
  return res['count'] as int;
});

final noticesProvider = FutureProvider.autoDispose.family<List<Notice>, bool>((ref, includeExpired) async =>
    _list(await ref.watch(apiProvider).get('/notices', query: {'includeExpired': includeExpired ? 'true' : null})).map(Notice.new).toList());

final noticeProvider = FutureProvider.autoDispose.family<Notice, String>(
    (ref, id) async => Notice(await ref.watch(apiProvider).get<Json>('/notices/$id')));

final noticeReadersProvider = FutureProvider.autoDispose.family<Json, String>(
    (ref, id) => ref.watch(apiProvider).get<Json>('/notices/$id/readers'));

/// Unread notices for the nav badge, refreshed every minute while the app is open.
final unreadNoticesProvider = FutureProvider.autoDispose<int>((ref) async {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final res = await ref.watch(apiProvider).get<Json>('/notices/unread-count');
  return res['count'] as int;
});
