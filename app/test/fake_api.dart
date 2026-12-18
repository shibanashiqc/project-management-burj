import 'dart:typed_data';

import 'package:burj_pm/core/api_client.dart';
import 'package:burj_pm/core/providers.dart';
import 'package:burj_pm/features/auth/auth_controller.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory API used by widget tests. Routes are matched by "METHOD /path".
class FakeApi extends ApiClient {
  FakeApi(this.routes) : super(baseUrl: 'http://test');
  final Map<String, Object? Function(Object? body)> routes;
  final calls = <String>[];

  Future<T> _handle<T>(String method, String path, [Object? body]) async {
    final key = '$method $path';
    calls.add(key);
    final h = routes[key];
    if (h == null) throw ApiException('No fake route for $key', statusCode: 404);
    return h(body) as T;
  }

  @override
  Future<T> get<T>(String path, {Map<String, dynamic>? query}) => _handle('GET', path);
  @override
  Future<T> post<T>(String path, [Object? body]) => _handle('POST', path, body);
  @override
  Future<T> patch<T>(String path, Object body) => _handle('PATCH', path, body);
  @override
  Future<T> put<T>(String path, Object body) => _handle('PUT', path, body);
  @override
  Future<T> delete<T>(String path) => _handle('DELETE', path);
  @override
  Future<Uint8List> download(String path) async => Uint8List(0);
}

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);
  String? token;
  @override
  Future<void> clear() async => token = null;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String t) async => token = t;
}

Future<List<Override>> testOverrides(ApiClient api, {String? token}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return [
    sharedPrefsProvider.overrideWithValue(prefs),
    tokenStoreProvider.overrideWithValue(MemoryTokenStore(token)),
    apiFactoryProvider.overrideWithValue(({String? token, void Function()? onUnauthorized}) => api),
  ];
}

Map<String, dynamic> userJson(String role, {String id = 'u1', String name = 'Test User'}) =>
    {'id': id, 'name': name, 'email': '${role.toLowerCase()}@test.local', 'role': role, 'active': true};

final settingsJson = {'id': 1, 'companyName': 'Burj Sydney', 'currency': 'AED', 'vatRate': 5};

Map<String, dynamic> dashboardJson({bool finance = true}) => {
      'projects': {'PLANNED': 2, 'ONGOING': 3, 'ON_HOLD': 0, 'COMPLETED': 1, 'CLOSED': 0, 'ARCHIVED': 0},
      'work': {'pending': 2, 'ongoing': 3, 'completed': 1},
      'tasks': {'PENDING': 4, 'IN_PROGRESS': 2, 'COMPLETED': 5},
      'overdueProjects': [
        {'id': 'p1', 'code': 'PRJ-2026-0001', 'name': 'GRP Tank', 'expectedCompletionDate': '2026-11-01T00:00:00.000Z', 'priority': 'HIGH', 'supervisor': {'name': 'Sam'}}
      ],
      'upcomingDeadlines': [],
      'recentReports': [],
      'finance': finance ? {'totalInvoiced': 10500, 'totalReceived': 4000, 'totalOutstanding': 6500, 'overdueInvoices': 1} : null,
    };

Map<String, dynamic> projectJson({String status = 'ONGOING', String supervisorId = 'sup1', bool withMoney = true}) => {
      'id': 'p1',
      'code': 'PRJ-2026-0001',
      'name': 'GRP Water Tank Installation',
      'status': status,
      'priority': 'HIGH',
      'workCategory': 'GRP_PRODUCTS',
      'workSubCategory': 'GRP TANKS',
      'clientId': 'c1',
      'client': {'id': 'c1', 'companyName': 'Acme LLC', 'trn': '100200300400500'},
      'supervisorId': supervisorId,
      'supervisor': {'id': supervisorId, 'name': 'Sam Supervisor'},
      'location': 'Al Quoz, Dubai',
      'expectedCompletionDate': '2030-01-01T00:00:00.000Z',
      'startDate': '2026-12-01T00:00:00.000Z',
      'advanceReceived': false,
      'materialsPending': false,
      'completionVerified': false,
      'progress': 40,
      'openSnags': 1,
      'hasCompletionCertificate': false,
      'closeBlockers': ['Project must be marked completed first'],
      'members': [
        {'user': {'id': 'e1', 'name': 'Worker One', 'role': 'EMPLOYEE'}}
      ],
      'taskSummary': {'total': 3, 'pending': 1, 'inProgress': 1, 'completed': 1},
      if (withMoney) 'contractValue': 85000,
    };
