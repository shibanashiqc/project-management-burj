import 'dart:typed_data';

import 'api_client.dart';

/// Offline stand-in for the backend, used by "Explore demo" on the login
/// screen and by the screenshot tests. Holds realistic sample data in memory;
/// changes last until the app is closed or the user signs out.
class DemoApi extends ApiClient {
  DemoApi({required this.role}) : super(baseUrl: 'http://demo.local');

  /// One of ADMIN, MANAGER, SUPERVISOR, ACCOUNTS.
  final String role;

  static DemoStore _store = DemoStore();

  /// Starts again from the original sample data.
  static void reset() => _store = DemoStore();

  /// Demo sign-in accounts, one per role.
  static const users = {
    'ADMIN': ('u-admin', 'Aisha Rahman'),
    'MANAGER': ('u-pm', 'Omar Siddiqui'),
    'SUPERVISOR': ('sup1', 'Rashid Khan'),
    'ACCOUNTS': ('u-acc', 'Priya Nair'),
  };

  Map<String, dynamic> get me {
    final (id, name) = users[role]!;
    return {'id': id, 'name': name, 'email': '${role.toLowerCase()}@demo.burjpm.app', 'role': role, 'active': true};
  }

  Future<T> _run<T>(String method, String path, [Object? body, Map<String, dynamic>? query]) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final b = body is Map ? body.cast<String, dynamic>() : <String, dynamic>{};
    return _store.handle(method, path, b, query ?? const {}, this) as T;
  }

  @override
  Future<T> get<T>(String path, {Map<String, dynamic>? query}) => _run('GET', path, null, query);
  @override
  Future<T> post<T>(String path, [Object? body]) => _run('POST', path, body);
  @override
  Future<T> patch<T>(String path, Object body) => _run('PATCH', path, body);
  @override
  Future<T> put<T>(String path, Object body) => _run('PUT', path, body);
  @override
  Future<T> delete<T>(String path) => _run('DELETE', path);

  @override
  Future<Map<String, dynamic>> upload(String path, {required String fileName, required Uint8List bytes, required String mimeType, Map<String, String> fields = const {}}) =>
      _run('POST', path, {...fields, 'fileName': fileName, 'mimeType': mimeType, 'size': bytes.length});

  @override
  Future<Uint8List> download(String path) async => throw ApiException('Files are not stored in demo mode.');
}

typedef DemoJson = Map<String, dynamic>;

String _d(int days) => DateTime.now().add(Duration(days: days)).toUtc().toIso8601String();

String _month(int back) {
  final n = DateTime.now();
  final m = DateTime(n.year, n.month - back);
  return '${m.year}-${m.month.toString().padLeft(2, '0')}';
}

class DemoStore {
  DemoStore() {
    _seed();
  }

  int _seq = 100;
  String _id(String prefix) => '$prefix${_seq++}';

  DemoJson settings = {'id': 1, 'companyName': 'Burj Sydney', 'companyTrn': '100987654300003', 'currency': 'AED', 'vatRate': 5};
  final users = <DemoJson>[];
  final clients = <DemoJson>[];
  final projects = <DemoJson>[];
  final tasks = <DemoJson>[];
  final reports = <DemoJson>[];
  final purchases = <DemoJson>[];
  final snags = <DemoJson>[];
  final attachments = <DemoJson>[];
  final expenses = <DemoJson>[];
  final invoices = <DemoJson>[];
  final notifications = <DemoJson>[];
  final notices = <DemoJson>[];
  /// Notice id -> user ids that have read it.
  final noticeReads = <String, Set<String>>{};

  void _seed() {
    users.addAll([
      {'id': 'u-admin', 'name': 'Aisha Rahman', 'role': 'ADMIN', 'email': 'admin@demo.burjpm.app', 'designation': 'General Manager', 'active': true},
      {'id': 'u-pm', 'name': 'Omar Siddiqui', 'role': 'MANAGER', 'email': 'pm@demo.burjpm.app', 'designation': 'Project Manager', 'active': true},
      {'id': 'sup1', 'name': 'Rashid Khan', 'role': 'SUPERVISOR', 'email': 'rashid@demo.burjpm.app', 'designation': 'Site Supervisor', 'phone': '+971 50 555 0101', 'active': true},
      {'id': 'sup2', 'name': 'Sanjay Pillai', 'role': 'SUPERVISOR', 'email': 'sanjay@demo.burjpm.app', 'designation': 'Site Supervisor', 'phone': '+971 50 555 0102', 'active': true},
      {'id': 'u-acc', 'name': 'Priya Nair', 'role': 'ACCOUNTS', 'email': 'accounts@demo.burjpm.app', 'designation': 'Accountant', 'active': true},
      for (final (i, n) in ['Arjun Nair', 'Bilal Ahmed', 'Ramesh Kumar', 'Joseph Mathew', 'Imran Shaikh'].indexed)
        {'id': 'e$i', 'name': n, 'role': 'EMPLOYEE', 'designation': i < 2 ? 'Fabricator' : 'Helper', 'active': true},
    ]);
    final cs = ['Emaar Facilities', 'Dubai Holding', 'Nakheel Malls', 'Jumeirah Villas', 'Al Futtaim Logistics', 'Meraas'];
    final people = ['Omar Haddad', 'Priya Menon', 'Khalid Saeed', 'Laura Chen', 'Hassan Ali', 'Fatima Noor'];
    for (final (i, c) in cs.indexed) {
      clients.add({
        'id': 'c$i',
        'companyName': c,
        'address': 'PO Box ${1200 + i * 37}, Dubai, UAE',
        'trn': '10023456780000$i',
        'peppolId': i.isEven ? '0235:10023456780000$i' : null,
        'contactPerson': people[i],
        'contactNumber': '+971 50 12$i 4567',
        'email': 'projects@${c.split(' ').first.toLowerCase()}.ae',
      });
    }
    DemoJson p(String id, String code, String name, int client, String status, int progress, int dueIn,
            {String priority = 'MEDIUM', String cat = 'GRP_PRODUCTS', String sub = 'GRP TANKS', String? sup = 'sup1', int value = 185000}) =>
        {
          'id': id,
          'code': code,
          'name': name,
          'status': status,
          'priority': priority,
          'workCategory': cat,
          'workSubCategory': sub,
          'clientId': 'c$client',
          'supervisorId': sup,
          'memberIds': ['e0', 'e1', 'e2'],
          'location': ['Al Quoz Industrial 3, Dubai', 'Business Bay, Dubai', 'Jebel Ali, Dubai'][client % 3],
          'mapsLink': 'https://maps.google.com/?q=25.13,55.23',
          'objectives': 'Deliver on time with zero safety incidents.',
          'scopeOfWork': 'Supply, fabricate and install as per approved drawings, including all fixings and site cleaning.',
          'lpoNumber': 'LPO-${55800 + client * 17}',
          'lpoDate': _d(-45),
          'quotationNumber': 'Q-2026-${110 + client}',
          'siteContactPerson': people[client],
          'siteContactNumber': '+971 55 300 40$client',
          'advanceReceived': status != 'PLANNED',
          'advanceAmount': status != 'PLANNED' ? (value * 0.2).round() : null,
          'advancePaymentMode': 'Bank transfer',
          'advanceReceivedDate': _d(-28),
          'contractValue': value,
          'startDate': _d(-30),
          'expectedCompletionDate': _d(dueIn),
          'workStartDate': status == 'PLANNED' ? null : _d(-25),
          'materialsPending': id == 'p2',
          'completionVerified': status == 'COMPLETED',
          'progress': progress,
        };
    projects.addAll([
      p('p1', 'PRJ-2026-0014', 'Roof GRP water tanks, Tower B', 0, 'ONGOING', 62, 9, priority: 'HIGH'),
      p('p2', 'PRJ-2026-0013', 'Car park shade structure', 1, 'ONGOING', 35, 21, cat: 'FABRICATION', sub: 'PARKING SHADE', sup: 'sup2', value: 240000),
      p('p3', 'PRJ-2026-0012', 'Perimeter chain-link fencing', 2, 'ONGOING', 88, -4, priority: 'HIGH', cat: 'FENCING', sub: 'NEW INSTALLATION FROM STORE', value: 96000),
      p('p4', 'PRJ-2026-0011', 'Swimming pool GRP lining', 3, 'PLANNED', 0, 40, priority: 'LOW', sub: 'SWIMMING POOL', sup: null, value: 74000),
      p('p5', 'PRJ-2026-0010', 'Warehouse mezzanine fabrication', 4, 'ON_HOLD', 20, 30, cat: 'FABRICATION', sub: 'MAINTENANCE WORKS', value: 310000),
      p('p6', 'PRJ-2026-0009', 'Villa compound fence relocation', 5, 'COMPLETED', 100, -10, cat: 'FENCING', sub: 'REMOVAL & RELOCATION', sup: 'sup2', value: 52000),
    ]);
    for (final pr in projects) {
      final id = pr['id'];
      final done = (pr['progress'] as int) ~/ 25;
      for (final (i, t) in ['Site survey and measurements', 'Material procurement', 'Fabrication', 'Installation', 'Testing and handover'].indexed) {
        tasks.add({
          'id': 't$id$i',
          'projectId': id,
          'title': t,
          'isMilestone': i == 4,
          'priority': i == 3 ? 'HIGH' : 'MEDIUM',
          'status': i < done ? 'COMPLETED' : (i == done && pr['status'] == 'ONGOING' ? 'IN_PROGRESS' : 'PENDING'),
          'progress': i < done ? 100 : (i == done && pr['status'] == 'ONGOING' ? 50 : 0),
          'assigneeId': 'e${i % 3}',
          'dueDate': _d(i * 5 - 10),
        });
      }
      if (pr['status'] != 'PLANNED') {
        for (var k = 0; k < 3; k++) {
          reports.add({
            'id': 'r$id$k',
            'projectId': id,
            'reportDate': _d(-k),
            'workDone': [
              'Panel assembly completed, started internal stays and ladder fixing.',
              'Base frame aligned and anchored, sealant applied on joints.',
              'Materials received and checked against delivery note.',
            ][k],
            'progressPercent': (pr['progress'] as int) - k * 5,
            'employeesWorked': 6 - k,
            'workingHours': 8,
            'remarks': k == 0 ? 'Crane booked for tomorrow 7 AM.' : null,
            'authorId': pr['supervisorId'] ?? 'sup1',
          });
        }
        purchases.addAll([
          {'id': 'pu${id}0', 'projectId': id, 'purchaseDate': _d(-20), 'item': 'GRP panels 1m x 1m (48 pcs)', 'vendor': 'Gulf Composites LLC', 'billNumber': 'GC-7781', 'amount': 18400, 'delivered': true},
          {'id': 'pu${id}1', 'projectId': id, 'purchaseDate': _d(-6), 'item': 'Stainless steel bolts and sealant', 'vendor': 'Al Noor Hardware', 'billNumber': 'AN-2231', 'amount': 2150, 'delivered': id != 'p2'},
        ]);
        snags.addAll([
          {'id': 's${id}0', 'projectId': id, 'description': 'Minor leak at panel joint, north side', 'status': 'OPEN'},
          {'id': 's${id}1', 'projectId': id, 'description': 'Touch-up paint on ladder brackets', 'status': id == 'p6' ? 'RESOLVED' : 'OPEN'},
        ]);
        expenses.addAll([
          {'id': 'x${id}0', 'projectId': id, 'category': 'LABOUR', 'expenseDate': _d(-7), 'amount': 14500, 'description': 'Site crew, 2 weeks'},
          {'id': 'x${id}1', 'projectId': id, 'category': 'TRANSPORTATION', 'expenseDate': _d(-12), 'amount': 1800, 'description': 'Truck and crane hire'},
        ]);
      }
      attachments.addAll([
        {'id': 'a${id}0', 'projectId': id, 'category': 'LPO', 'fileName': 'LPO-${pr['lpoNumber']}.pdf', 'mimeType': 'application/pdf', 'size': 184320, 'createdAt': _d(-40), 'uploadedById': 'u-pm'},
        {'id': 'a${id}1', 'projectId': id, 'category': 'DRAWING', 'fileName': 'Shop drawing rev B.pdf', 'mimeType': 'application/pdf', 'size': 902144, 'createdAt': _d(-35), 'uploadedById': 'u-pm'},
      ]);
    }
    DemoJson inv(String id, String no, String projectId, num total, num received, int expectedIn) {
      final pr = projects.firstWhere((x) => x['id'] == projectId);
      final c = clients.firstWhere((x) => x['id'] == pr['clientId']);
      return {
        'id': id,
        'projectId': projectId,
        'invoiceNumber': no,
        'invoiceDate': _d(expectedIn - 30),
        'companyName': c['companyName'],
        'lpoNumber': pr['lpoNumber'],
        'subtotal': total / 1.05,
        'vatRate': 5,
        'vatAmount': total - total / 1.05,
        'totalAmount': total,
        'amountReceived': received,
        'sentDate': _d(expectedIn - 29),
        'sentByMail': true,
        'sentWhatsApp': expectedIn < 0,
        'expectedPaymentDate': _d(expectedIn),
        'followUpDate': received < total ? _d(2) : null,
        'payments': [
          if (received > 0) {'id': 'pay$id', 'amount': received, 'paymentDate': _d(expectedIn - 5), 'mode': 'Bank transfer', 'reference': 'TT-${id.toUpperCase()}'},
        ],
      };
    }

    invoices.addAll([
      inv('i1', 'INV-2026-0042', 'p1', 99750, 0, 20),
      inv('i2', 'INV-2026-0041', 'p3', 68250, 20000, -6),
      inv('i3', 'INV-2026-0040', 'p2', 141750, 141750, -12),
      inv('i4', 'INV-2026-0039', 'p6', 52500, 0, -15),
    ]);
    notices.addAll([
      {
        'id': 'nt1', 'title': 'Office and sites closed for New Year', 'category': 'HOLIDAY', 'pinned': true, 'audience': <String>[],
        'body': 'The office and all project sites will be closed on 1 January. Work resumes on 2 January. Supervisors, please secure all sites and equipment before leaving on 31 December.',
        'expiresAt': _d(12), 'createdById': 'u-admin', 'createdAt': _d(-1),
      },
      {
        'id': 'nt2', 'title': 'Annual leave requests for January', 'category': 'LEAVE', 'pinned': false, 'audience': <String>[],
        'body': 'Please send your January leave requests to the Main Admin by 20 December so we can plan site cover. Approved leave will be shared here.',
        'expiresAt': null, 'createdById': 'u-admin', 'createdAt': _d(-3),
      },
      {
        'id': 'nt3', 'title': 'Safety: harnesses required for all roof work', 'category': 'URGENT', 'pinned': false, 'audience': ['SUPERVISOR', 'MANAGER'],
        'body': 'From Monday, nobody works on a roof without a harness and a second person present. Supervisors must note this in the daily report.',
        'expiresAt': null, 'createdById': 'u-admin', 'createdAt': _d(-6),
      },
    ]);
    noticeReads.addAll({'nt1': {'u-pm'}, 'nt2': {'u-pm', 'sup1', 'u-acc'}, 'nt3': {'u-pm'}});
    notifications.addAll([
      {'id': 'n0', 'type': 'NOTICE', 'title': 'Holiday notice: Office and sites closed for New Year', 'body': 'The office and all project sites will be closed on 1 January.', 'read': false, 'noticeId': 'nt1', 'createdAt': _d(-1)},
      {'id': 'n1', 'type': 'PROJECT_OVERDUE', 'title': 'Project overdue', 'body': 'PRJ-2026-0012 Perimeter chain-link fencing is 4 days past its completion date.', 'read': false, 'projectId': 'p3', 'createdAt': _d(0)},
      {'id': 'n2', 'type': 'PAYMENT_OVERDUE', 'title': 'Payment overdue', 'body': 'INV-2026-0041 for Nakheel Malls: AED 48,250.00 outstanding.', 'read': false, 'createdAt': _d(0)},
      {'id': 'n3', 'type': 'DEADLINE_APPROACHING', 'title': 'Deadline in 9 days', 'body': 'Roof GRP water tanks, Tower B is due soon.', 'read': false, 'projectId': 'p1', 'createdAt': _d(-1)},
      {'id': 'n4', 'type': 'MATERIALS_PENDING', 'title': 'Materials pending', 'body': 'Car park shade structure is waiting for steel sections.', 'read': true, 'projectId': 'p2', 'createdAt': _d(-2)},
      {'id': 'n5', 'type': 'COMPLETION_CERTIFICATE_PENDING', 'title': 'Completion certificate pending', 'body': 'Upload the signed certificate for Villa compound fence relocation.', 'read': true, 'projectId': 'p6', 'createdAt': _d(-3)},
    ]);
  }

  // ------------------------------------------------------------ helpers

  DemoJson? _user(String? id) => id == null ? null : users.where((u) => u['id'] == id).firstOrNull;
  DemoJson _userRef(String? id) {
    final u = _user(id);
    return u == null ? {'id': id, 'name': 'Unknown'} : {'id': u['id'], 'name': u['name'], 'role': u['role']};
  }

  bool _isActive(String s) => s == 'PLANNED' || s == 'ONGOING' || s == 'ON_HOLD';

  bool _overdue(DemoJson p) => _isActive(p['status']) && DateTime.parse(p['expectedCompletionDate']).isBefore(DateTime.now().subtract(const Duration(days: 1)));

  DemoJson _project(DemoJson p, {bool finance = true}) {
    final id = p['id'];
    final ts = tasks.where((t) => t['projectId'] == id).toList();
    final c = clients.firstWhere((x) => x['id'] == p['clientId'], orElse: () => {'id': p['clientId'], 'companyName': 'Unknown client'});
    final status = p['status'] as String;
    final hasCert = attachments.any((a) => a['projectId'] == id && a['category'] == 'COMPLETION_CERTIFICATE');
    return {
      ...p,
      if (!finance) ...{'contractValue': null, 'advanceAmount': null, 'retentionAmount': null},
      'client': c,
      'supervisor': p['supervisorId'] == null ? null : _userRef(p['supervisorId']),
      'members': [for (final m in (p['memberIds'] as List? ?? const [])) {'user': _userRef(m)}],
      'openSnags': snags.where((s) => s['projectId'] == id && s['status'] != 'RESOLVED').length,
      'hasCompletionCertificate': hasCert,
      'taskSummary': {
        'total': ts.length,
        'pending': ts.where((t) => t['status'] == 'PENDING').length,
        'inProgress': ts.where((t) => t['status'] == 'IN_PROGRESS').length,
        'completed': ts.where((t) => t['status'] == 'COMPLETED').length,
      },
      'closeBlockers': [
        if (status != 'COMPLETED') 'Project must be marked completed first',
        if (!hasCert) 'Upload the signed completion certificate',
        if (p['completionVerified'] != true) 'Verify the completed work',
      ],
    };
  }

  DemoJson _projectById(String id) => projects.firstWhere((p) => p['id'] == id, orElse: () => throw ApiException('Project not found', statusCode: 404));

  num _sum(Iterable<DemoJson> xs, String k) => xs.fold<num>(0, (a, x) => a + (x[k] as num? ?? 0));

  DemoJson _finance(String id) {
    final p = _projectById(id);
    final ex = expenses.where((e) => e['projectId'] == id);
    final material = _sum(purchases.where((x) => x['projectId'] == id), 'amount');
    num cat(String c) => _sum(ex.where((e) => e['category'] == c), 'amount');
    final costs = {'material': material, 'labour': cat('LABOUR'), 'transportation': cat('TRANSPORTATION'), 'equipmentRental': cat('EQUIPMENT_RENTAL'), 'other': cat('OTHER')};
    final total = costs.values.fold<num>(0, (a, b) => a + b);
    final inv = invoices.where((i) => i['projectId'] == id);
    final invoiced = _sum(inv, 'totalAmount');
    final received = _sum(inv, 'amountReceived');
    final value = p['contractValue'] as num? ?? 0;
    final profit = value - total;
    return {
      'costs': costs,
      'totalCost': total,
      'contractValue': value,
      'advanceReceived': p['advanceAmount'] ?? 0,
      'totalInvoiced': invoiced,
      'totalPaymentReceived': received,
      'outstandingAmount': invoiced - received,
      'actualProfit': profit,
      'profitMargin': value == 0 ? 0 : (profit / value * 100).toStringAsFixed(1),
    };
  }

  String _paymentStatus(DemoJson i) {
    final r = i['amountReceived'] as num, t = i['totalAmount'] as num;
    return r <= 0 ? 'NOT_RECEIVED' : (r >= t ? 'RECEIVED' : 'PARTIAL');
  }

  DemoJson _invoice(DemoJson i) {
    final p = projects.where((x) => x['id'] == i['projectId']).firstOrNull;
    return {...i, 'paymentStatus': _paymentStatus(i), 'project': p == null ? null : {'id': p['id'], 'code': p['code'], 'name': p['name']}};
  }

  DemoJson _dashboard(bool finance) {
    int count(String s) => projects.where((p) => p['status'] == s).length;
    final overdue = projects.where(_overdue).toList();
    final soon = projects.where((p) {
      if (!_isActive(p['status'])) return false;
      final d = DateTime.parse(p['expectedCompletionDate']).difference(DateTime.now()).inDays;
      return d >= 0 && d <= 10;
    }).toList();
    DemoJson line(DemoJson p) => {
          'id': p['id'],
          'code': p['code'],
          'name': p['name'],
          'expectedCompletionDate': p['expectedCompletionDate'],
          'priority': p['priority'],
          'supervisor': p['supervisorId'] == null ? null : _userRef(p['supervisorId']),
        };
    final recent = [...reports]..sort((a, b) => (b['reportDate'] as String).compareTo(a['reportDate']));
    final invoiced = _sum(invoices, 'totalAmount');
    final received = _sum(invoices, 'amountReceived');
    final now = DateTime.now();
    return {
      'projects': {for (final s in ['PLANNED', 'ONGOING', 'ON_HOLD', 'COMPLETED', 'CLOSED', 'ARCHIVED']) s: count(s) + (s == 'CLOSED' ? 6 : s == 'COMPLETED' ? 3 : 0)},
      'work': {'pending': count('PLANNED'), 'ongoing': count('ONGOING') + count('ON_HOLD'), 'completed': count('COMPLETED')},
      'tasks': {for (final s in ['PENDING', 'IN_PROGRESS', 'COMPLETED']) s: tasks.where((t) => t['status'] == s).length},
      'overdueProjects': overdue.map(line).toList(),
      'upcomingDeadlines': soon.map(line).toList(),
      'recentReports': [
        for (final r in recent.take(4))
          {...r, 'project': {'id': r['projectId'], 'name': _projectById(r['projectId'])['name']}, 'author': _userRef(r['authorId'])},
      ],
      'finance': finance
          ? {
              'totalInvoiced': invoiced + 1000000,
              'totalReceived': received + 780000,
              'totalOutstanding': invoiced - received + 220000,
              'overdueInvoices': invoices.where((i) => _paymentStatus(i) != 'RECEIVED' && DateTime.parse(i['expectedPaymentDate']).isBefore(now)).length,
            }
          : null,
      'trend': [
        for (final (i, v) in [(180000, 120000), (210000, 190000), (165000, 150000), (240000, 175000), (260000, 210000), (229500, 97300)].indexed)
          {'month': _month(5 - i), 'completedProjects': [1, 2, 0, 2, 1, 1][i], 'invoiced': finance ? v.$1 : 0, 'received': finance ? v.$2 : 0},
      ],
    };
  }

  List<DemoJson> _byProject(List<DemoJson> list, String id, {DemoJson Function(DemoJson)? map}) =>
      [for (final x in list.where((x) => x['projectId'] == id)) map == null ? x : map(x)];

  DemoJson _add(List<DemoJson> list, String prefix, DemoJson body) {
    final item = {'id': _id(prefix), 'createdAt': DateTime.now().toUtc().toIso8601String(), ...body};
    list.insert(0, item);
    return item;
  }

  DemoJson _patch(List<DemoJson> list, String id, DemoJson body) {
    final i = list.indexWhere((x) => x['id'] == id);
    if (i < 0) throw ApiException('Not found', statusCode: 404);
    list[i] = {...list[i], ...body};
    return list[i];
  }

  void _remove(List<DemoJson> list, String id) => list.removeWhere((x) => x['id'] == id);

  // ------------------------------------------------------------ notices

  List<DemoJson> _noticeAudience(DemoJson n) {
    final roles = List<String>.from(n['audience'] ?? const []);
    return users.where((u) => u['role'] != 'EMPLOYEE' && u['id'] != n['createdById'] && (roles.isEmpty || u['role'] == 'ADMIN' || roles.contains(u['role']))).toList();
  }

  bool _noticeVisible(DemoJson n, String role) {
    final roles = List<String>.from(n['audience'] ?? const []);
    return role == 'ADMIN' || roles.isEmpty || roles.contains(role);
  }

  bool _noticeExpired(DemoJson n) => n['expiresAt'] != null && DateTime.parse(n['expiresAt']).isBefore(DateTime.now());

  DemoJson _notice(DemoJson n, DemoApi api) {
    final me = api.me['id'];
    return {
      ...n,
      'createdBy': _userRef(n['createdById']),
      'read': n['createdById'] == me || (noticeReads[n['id']]?.contains(me) ?? false),
      'expired': _noticeExpired(n),
      if (api.role == 'ADMIN') 'readCount': noticeReads[n['id']]?.length ?? 0,
    };
  }

  Object _getNotices(List<String> seg, Map<String, dynamic> query, DemoApi api) {
    final visible = notices.where((n) => _noticeVisible(n, api.role)).toList();
    if (seg.length == 1 || seg[1] == 'unread-count') {
      final showExpired = api.role == 'ADMIN' && query['includeExpired'] == 'true';
      final list = [for (final n in visible.where((n) => showExpired || !_noticeExpired(n))) _notice(n, api)]
        ..sort((a, b) => a['pinned'] != b['pinned'] ? (a['pinned'] == true ? -1 : 1) : (b['createdAt'] as String).compareTo(a['createdAt'] as String));
      if (seg.length > 1) return {'count': list.where((n) => n['read'] != true).length};
      return list;
    }
    final n = visible.where((n) => n['id'] == seg[1]).firstOrNull;
    if (n == null) throw ApiException('Notice not found', statusCode: 404);
    if (seg.length > 2 && seg[2] == 'readers') {
      final reads = noticeReads[n['id']] ?? const <String>{};
      final people = [
        for (final u in _noticeAudience(n)) {'userId': u['id'], 'name': u['name'], 'role': u['role'], 'readAt': reads.contains(u['id']) ? n['createdAt'] : null},
      ]..sort((a, b) => (a['readAt'] == null ? 1 : 0) - (b['readAt'] == null ? 1 : 0));
      return {'total': people.length, 'read': people.where((p) => p['readAt'] != null).length, 'people': people};
    }
    return _notice(n, api);
  }

  // ------------------------------------------------------------ routing

  Object? handle(String method, String path, DemoJson body, Map<String, dynamic> query, DemoApi api) {
    final seg = path.split('?').first.split('/').where((s) => s.isNotEmpty).toList();
    final role = api.role;
    final finance = role != 'SUPERVISOR';
    final key = '$method ${seg.isEmpty ? '' : seg.first}';

    switch (key) {
      case 'GET auth':
        return api.me;
      case 'POST auth':
        return {'ok': true};
      case 'GET settings':
        return settings;
      case 'PATCH settings':
        settings = {...settings, ...body};
        return settings;
      case 'GET dashboard':
        return _dashboard(finance);
      case 'GET accounts':
        final invoiced = _sum(invoices, 'totalAmount'), received = _sum(invoices, 'amountReceived');
        final now = DateTime.now();
        return {
          'totalInvoiced': invoiced,
          'totalReceived': received,
          'totalOutstanding': invoiced - received,
          'overdueCount': invoices.where((i) => _paymentStatus(i) != 'RECEIVED' && DateTime.parse(i['expectedPaymentDate']).isBefore(now)).length,
          'followUps': [for (final i in invoices.where((i) => i['followUpDate'] != null && _paymentStatus(i) != 'RECEIVED')) _invoice(i)],
        };
      case 'GET notifications':
        if (seg.length > 1 && seg[1] == 'unread-count') return {'count': notifications.where((n) => n['read'] != true).length};
        return notifications;
      case 'POST notifications':
        if (seg.length > 1 && seg[1] == 'read-all') {
          for (final n in notifications) {
            n['read'] = true;
          }
        } else if (seg.length > 1 && seg[1] == 'run-checks') {
          return {'created': 0};
        } else if (seg.length > 2) {
          _patch(notifications, seg[1], {'read': true});
        }
        return {'ok': true};
      case 'GET notices':
        return _getNotices(seg, query, api);
      case 'POST notices':
        if (seg.length > 2 && seg[2] == 'read') {
          (noticeReads[seg[1]] ??= {}).add(api.me['id']);
          for (final n in notifications.where((n) => n['noticeId'] == seg[1])) {
            n['read'] = true;
          }
          return {'success': true};
        }
        final n = {
          'id': _id('nt'), 'title': body['title'], 'body': body['body'], 'category': body['category'] ?? 'GENERAL', 'pinned': body['pinned'] ?? false,
          'audience': List<String>.from(body['audience'] ?? const []), 'expiresAt': body['expiresAt'], 'createdById': api.me['id'], 'createdAt': DateTime.now().toUtc().toIso8601String(),
        };
        notices.add(n);
        return {..._notice(n, api), 'sentTo': _noticeAudience(n).length};
      case 'PATCH notices':
        return _notice(_patch(notices, seg[1], body), api);
      case 'DELETE notices':
        _remove(notices, seg[1]);
        notifications.removeWhere((n) => n['noticeId'] == seg[1]);
        return {'success': true};
      case 'GET clients':
        return [
          for (final c in clients) {...c, 'projectCount': projects.where((p) => p['clientId'] == c['id']).length},
        ];
      case 'POST clients':
        return _add(clients, 'c', body);
      case 'PATCH clients':
        return _patch(clients, seg[1], body);
      case 'DELETE clients':
        _remove(clients, seg[1]);
        return {'ok': true};
      case 'GET users':
        return users.where((u) => u['active'] != false).toList();
      case 'POST users':
        return _add(users, 'u', {'active': true, ...body}..remove('password'));
      case 'PATCH users':
        return _patch(users, seg[1], body..remove('password'));
      case 'DELETE users':
        return _patch(users, seg[1], {'active': false});
      case 'GET projects':
        if (seg.length == 1) {
          final status = query['status'] as String?;
          final search = (query['search'] as String?)?.toLowerCase();
          final clientId = query['clientId'] as String?;
          return [
            for (final p in projects)
              if ((status == null ? _isActive(p['status']) || p['status'] == 'COMPLETED' : p['status'] == status) &&
                  (clientId == null || p['clientId'] == clientId) &&
                  (role != 'SUPERVISOR' || p['supervisorId'] == api.me['id']) &&
                  (search == null ||
                      '${p['name']} ${p['code']} ${p['lpoNumber']} ${_project(p)['client']['companyName']}'.toLowerCase().contains(search)))
                _project(p, finance: finance),
          ];
        }
        final id = seg[1];
        if (seg.length == 2) return _project(_projectById(id), finance: finance);
        return switch (seg[2]) {
          'tasks' => _byProject(tasks, id, map: (t) => {...t, 'assignee': t['assigneeId'] == null ? null : _userRef(t['assigneeId'])}),
          'daily-reports' => _byProject(reports, id, map: (r) => {...r, 'author': _userRef(r['authorId'])}),
          'purchases' => _byProject(purchases, id),
          'snags' => _byProject(snags, id),
          'attachments' => _byProject(attachments, id, map: (a) => {...a, 'uploadedBy': _userRef(a['uploadedById'])}),
          'expenses' => _byProject(expenses, id),
          'finance' => _finance(id),
          'report' => {
              'schedule': {'plannedDays': 60, 'actualDays': 64, 'delayDays': 4},
              'labour': {'reportDays': _byProject(reports, id).length, 'manDays': 46, 'manHours': 368},
              'tasks': _byProject(tasks, id),
              'finance': finance ? _finance(id) : null,
            },
          _ => throw ApiException('Not available in demo mode'),
        };
      case 'POST projects':
        if (seg.length == 1) {
          final n = projects.length + 9;
          final created = {
            'code': 'PRJ-2026-${(n + 6).toString().padLeft(4, '0')}',
            'status': 'PLANNED',
            'priority': 'MEDIUM',
            'progress': 0,
            'advanceReceived': false,
            'materialsPending': false,
            'completionVerified': false,
            'expectedCompletionDate': _d(30),
            ...body,
          };
          return _project(_add(projects, 'p', created));
        }
        final id = seg[1];
        final me = api.me['id'];
        switch (seg[2]) {
          case 'status':
            final s = body['status'] as String;
            return _project(_patch(projects, id, {
              'status': s,
              if (s == 'ONGOING') 'workStartDate': body['date'] ?? DateTime.now().toUtc().toIso8601String(),
              if (s == 'COMPLETED') ...{'completionDate': body['date'] ?? DateTime.now().toUtc().toIso8601String(), 'progress': 100},
            }));
          case 'close':
            return _project(_patch(projects, id, {...body, 'status': 'CLOSED'}));
          case 'archive':
            return _project(_patch(projects, id, {'status': 'ARCHIVED'}));
          case 'review':
            return _project(_patch(projects, id, body));
          case 'tasks':
            return _add(tasks, 't', {'projectId': id, 'status': 'PENDING', 'progress': 0, 'priority': 'MEDIUM', 'isMilestone': false, ...body});
          case 'daily-reports':
            return _add(reports, 'r', {'projectId': id, 'authorId': me, 'reportDate': DateTime.now().toUtc().toIso8601String(), ...body});
          case 'purchases':
            return _add(purchases, 'pu', {'projectId': id, 'delivered': false, ...body});
          case 'snags':
            return _add(snags, 's', {'projectId': id, 'status': 'OPEN', ...body});
          case 'expenses':
            return _add(expenses, 'x', {'projectId': id, ...body});
          case 'attachments':
            return _add(attachments, 'a', {'projectId': id, 'uploadedById': me, 'category': body['category'] ?? 'DOCUMENT', ...body});
        }
        throw ApiException('Not available in demo mode');
      case 'PATCH projects':
        return _project(_patch(projects, seg[1], body));
      case 'PATCH tasks':
        return _patch(tasks, seg[1], body);
      case 'DELETE tasks':
        _remove(tasks, seg[1]);
        return {'ok': true};
      case 'PATCH purchases':
        return _patch(purchases, seg[1], body);
      case 'DELETE purchases':
        _remove(purchases, seg[1]);
        return {'ok': true};
      case 'PATCH snags':
        return _patch(snags, seg[1], body);
      case 'DELETE snags':
        _remove(snags, seg[1]);
        return {'ok': true};
      case 'DELETE expenses':
        _remove(expenses, seg[1]);
        return {'ok': true};
      case 'DELETE attachments':
        _remove(attachments, seg[1]);
        return {'ok': true};
      case 'GET invoices':
        if (seg.length > 1) return _invoice(invoices.firstWhere((i) => i['id'] == seg[1], orElse: () => throw ApiException('Invoice not found', statusCode: 404)));
        final status = query['paymentStatus'] as String?;
        final search = (query['search'] as String?)?.toLowerCase();
        final pid = query['projectId'] as String?;
        return [
          for (final i in invoices)
            if ((status == null || _paymentStatus(i) == status) &&
                (pid == null || i['projectId'] == pid) &&
                (search == null || '${i['invoiceNumber']} ${i['companyName']}'.toLowerCase().contains(search)))
              _invoice(i),
        ];
      case 'POST invoices':
        if (seg.length == 1) {
          final sub = num.tryParse('${body['subtotal']}') ?? 0;
          final rate = num.tryParse('${body['vatRate'] ?? settings['vatRate']}') ?? 5;
          final vat = sub * rate / 100;
          final p = projects.where((x) => x['id'] == body['projectId']).firstOrNull;
          final c = p == null ? null : clients.where((x) => x['id'] == p['clientId']).firstOrNull;
          return _invoice(_add(invoices, 'i', {
            'invoiceNumber': 'INV-2026-${(invoices.length + 39).toString().padLeft(4, '0')}',
            'invoiceDate': DateTime.now().toUtc().toIso8601String(),
            'companyName': c?['companyName'] ?? '',
            'amountReceived': 0,
            'payments': <DemoJson>[],
            'expectedPaymentDate': _d(30),
            ...body,
            'subtotal': sub,
            'vatRate': rate,
            'vatAmount': vat,
            'totalAmount': sub + vat,
          }));
        }
        final inv = invoices.firstWhere((i) => i['id'] == seg[1]);
        final amount = num.tryParse('${body['amount']}') ?? 0;
        (inv['payments'] as List).add({'id': _id('pay'), 'paymentDate': DateTime.now().toUtc().toIso8601String(), ...body, 'amount': amount});
        inv['amountReceived'] = (inv['amountReceived'] as num) + amount;
        return _invoice(inv);
      case 'PATCH invoices':
        return _invoice(_patch(invoices, seg[1], body));
      case 'DELETE payments':
        for (final i in invoices) {
          final pays = i['payments'] as List;
          final hit = pays.where((p) => p['id'] == seg[1]).firstOrNull;
          if (hit != null) {
            pays.remove(hit);
            i['amountReceived'] = (i['amountReceived'] as num) - (hit['amount'] as num);
          }
        }
        return {'ok': true};
    }
    throw ApiException('This action is not available in demo mode.');
  }
}
