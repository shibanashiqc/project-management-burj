// Data models for the API. Money values arrive as JSON numbers.

double? _d(dynamic v) => v == null ? null : (v as num).toDouble();
DateTime? _dt(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();
String? _s(dynamic v) => v as String?;

enum Role {
  admin('ADMIN', 'Main Admin'),
  manager('MANAGER', 'Project Manager'),
  supervisor('SUPERVISOR', 'Site Supervisor'),
  accounts('ACCOUNTS', 'Accounts'),
  employee('EMPLOYEE', 'Employee');

  const Role(this.api, this.label);
  final String api;
  final String label;

  static Role parse(String v) => Role.values.firstWhere((r) => r.api == v, orElse: () => Role.employee);

  bool get canManageProjects => this == admin || this == manager;
  bool get seesAllProjects => canManageProjects || this == accounts;
  bool get seesFinance => seesAllProjects;
  bool get canWriteFinance => this == admin || this == accounts;
  bool get canRecordSite => this == admin || this == manager || this == supervisor;
  bool get canLogin => this != employee;
}

class AppUser {
  AppUser({required this.id, required this.name, required this.role, this.email, this.phone, this.designation, this.active = true});
  final String id;
  final String name;
  final Role role;
  final String? email;
  final String? phone;
  final String? designation;
  final bool active;

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'],
        name: j['name'],
        role: Role.parse(j['role'] ?? 'EMPLOYEE'),
        email: _s(j['email']),
        phone: _s(j['phone']),
        designation: _s(j['designation']),
        active: j['active'] ?? true,
      );
}

class Client {
  Client({required this.id, required this.companyName, this.address, this.trn, this.peppolId, this.contactPerson, this.contactNumber, this.email, this.projectCount = 0});
  final String id;
  final String companyName;
  final String? address, trn, peppolId, contactPerson, contactNumber, email;
  final int projectCount;

  factory Client.fromJson(Map<String, dynamic> j) => Client(
        id: j['id'],
        companyName: j['companyName'],
        address: _s(j['address']),
        trn: _s(j['trn']),
        peppolId: _s(j['peppolId']),
        contactPerson: _s(j['contactPerson']),
        contactNumber: _s(j['contactNumber']),
        email: _s(j['email']),
        projectCount: (j['_count']?['projects'] as int?) ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'companyName': companyName,
        'address': address,
        'trn': trn,
        'peppolId': peppolId,
        'contactPerson': contactPerson,
        'contactNumber': contactNumber,
        'email': email,
      }..removeWhere((k, v) => v == null || (v is String && v.isEmpty));
}

enum ProjectStatus {
  planned('PLANNED', 'Planned'),
  ongoing('ONGOING', 'Ongoing'),
  onHold('ON_HOLD', 'On hold'),
  completed('COMPLETED', 'Completed'),
  closed('CLOSED', 'Closed'),
  archived('ARCHIVED', 'Archived');

  const ProjectStatus(this.api, this.label);
  final String api;
  final String label;
  static ProjectStatus parse(String v) => values.firstWhere((s) => s.api == v);
}

enum Priority {
  high('HIGH', 'High'),
  medium('MEDIUM', 'Medium'),
  low('LOW', 'Low');

  const Priority(this.api, this.label);
  final String api;
  final String label;
  static Priority parse(String v) => values.firstWhere((s) => s.api == v);
}

enum WorkCategory {
  grp('GRP_PRODUCTS', 'GRP Products', ['GRP TANKS', 'GRP LINING', 'SWIMMING POOL', 'OTHER']),
  fabrication('FABRICATION', 'Fabrication', ['PARKING SHADE', 'MAINTENANCE WORKS', 'CIVIL', 'ELECTRICAL', 'OTHER']),
  fencing('FENCING', 'Fencing', [
    'NEW INSTALLATION FROM STORE',
    'REMOVAL & RELOCATION',
    'REMOVAL & STORAGE',
    'PLYWOOD FENCING',
    'CORRUGATED FENCING',
    'CHAINLINK FENCING',
    'MESH PANEL FENCING',
    'GREEN NET',
    'OTHER',
  ]);

  const WorkCategory(this.api, this.label, this.subCategories);
  final String api;
  final String label;
  final List<String> subCategories;
  static WorkCategory? parse(String? v) => v == null ? null : values.firstWhere((s) => s.api == v);
}

class Project {
  Project(this.json);
  final Map<String, dynamic> json;

  String get id => json['id'];
  String get code => json['code'];
  String get name => json['name'];
  ProjectStatus get status => ProjectStatus.parse(json['status']);
  Priority get priority => Priority.parse(json['priority']);
  WorkCategory? get workCategory => WorkCategory.parse(json['workCategory']);
  String? get workSubCategory => _s(json['workSubCategory']);
  String? get clientId => _s(json['clientId']);
  String get clientName => (json['client']?['companyName'] as String?) ?? '';
  String? get supervisorId => _s(json['supervisorId']);
  String? get supervisorName => json['supervisor']?['name'] as String?;
  String? get location => _s(json['location']);
  String? get mapsLink => _s(json['mapsLink']);
  String? get objectives => _s(json['objectives']);
  String? get lpoNumber => _s(json['lpoNumber']);
  DateTime? get lpoDate => _dt(json['lpoDate']);
  String? get quotationNumber => _s(json['quotationNumber']);
  String? get siteContactPerson => _s(json['siteContactPerson']);
  String? get siteContactNumber => _s(json['siteContactNumber']);
  bool get advanceReceived => json['advanceReceived'] == true;
  double? get advanceAmount => _d(json['advanceAmount']);
  String? get advancePaymentMode => _s(json['advancePaymentMode']);
  DateTime? get advanceReceivedDate => _dt(json['advanceReceivedDate']);
  double? get contractValue => _d(json['contractValue']);
  double? get retentionAmount => _d(json['retentionAmount']);
  DateTime? get retentionDueDate => _dt(json['retentionDueDate']);
  String? get scopeOfWork => _s(json['scopeOfWork']);
  String? get remarks => _s(json['remarks']);
  String? get assignmentRemarks => _s(json['assignmentRemarks']);
  DateTime? get startDate => _dt(json['startDate']);
  DateTime? get expectedCompletionDate => _dt(json['expectedCompletionDate']);
  DateTime? get workStartDate => _dt(json['workStartDate']);
  DateTime? get completionDate => _dt(json['completionDate']);
  bool get materialsPending => json['materialsPending'] == true;
  String? get executionRemarks => _s(json['executionRemarks']);
  bool get completionVerified => json['completionVerified'] == true;
  String? get closingRemarks => _s(json['closingRemarks']);
  String? get finalReport => _s(json['finalReport']);
  String? get improvements => _s(json['improvements']);
  int get progress => (json['progress'] as int?) ?? 0;
  int get openSnags => (json['openSnags'] as int?) ?? 0;
  bool get hasCompletionCertificate => json['hasCompletionCertificate'] == true;
  List<String> get closeBlockers => ((json['closeBlockers'] as List?) ?? []).cast<String>();
  List<AppUser> get members =>
      ((json['members'] as List?) ?? []).map((m) => AppUser.fromJson(m['user'] as Map<String, dynamic>)).toList();
  Map<String, dynamic> get taskSummary => (json['taskSummary'] as Map<String, dynamic>?) ?? {};

  bool get isOverdue {
    final due = expectedCompletionDate;
    if (due == null) return false;
    final active = status == ProjectStatus.planned || status == ProjectStatus.ongoing || status == ProjectStatus.onHold;
    return active && due.isBefore(DateTime.now().subtract(const Duration(days: 1)));
  }
}

enum TaskStatus {
  pending('PENDING', 'Pending'),
  inProgress('IN_PROGRESS', 'In progress'),
  completed('COMPLETED', 'Completed');

  const TaskStatus(this.api, this.label);
  final String api;
  final String label;
  static TaskStatus parse(String v) => values.firstWhere((s) => s.api == v);
}

class TaskItem {
  TaskItem(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'];
  String get title => json['title'];
  String? get description => _s(json['description']);
  bool get isMilestone => json['isMilestone'] == true;
  String? get assigneeId => _s(json['assigneeId']);
  String? get assigneeName => json['assignee']?['name'] as String?;
  Priority get priority => Priority.parse(json['priority']);
  TaskStatus get status => TaskStatus.parse(json['status']);
  int get progress => json['progress'] as int;
  DateTime? get startDate => _dt(json['startDate']);
  DateTime? get dueDate => _dt(json['dueDate']);
}

class DailyReport {
  DailyReport(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'];
  DateTime get reportDate => DateTime.parse(json['reportDate']);
  String get workDone => json['workDone'];
  int get progressPercent => json['progressPercent'] as int;
  int get employeesWorked => json['employeesWorked'] as int;
  double get workingHours => _d(json['workingHours']) ?? 0;
  String? get remarks => _s(json['remarks']);
  String get authorName => json['author']?['name'] ?? '';
  List<Attachment> get attachments => ((json['attachments'] as List?) ?? []).map((a) => Attachment(a)).toList();
}

class Purchase {
  Purchase(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'];
  DateTime get purchaseDate => DateTime.parse(json['purchaseDate']);
  String get item => json['item'];
  String? get vendor => _s(json['vendor']);
  String? get billNumber => _s(json['billNumber']);
  double get amount => _d(json['amount']) ?? 0;
  bool get delivered => json['delivered'] == true;
  String? get remarks => _s(json['remarks']);
  List<Attachment> get attachments => ((json['attachments'] as List?) ?? []).map((a) => Attachment(a)).toList();
}

class Snag {
  Snag(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'];
  String get description => json['description'];
  bool get resolved => json['status'] == 'RESOLVED';
}

enum AttachmentCategory {
  lpo('LPO', 'LPO copy'),
  quotation('QUOTATION', 'Quotation copy'),
  scopeOfWork('SCOPE_OF_WORK', 'Scope of work'),
  drawing('DRAWING', 'Drawings'),
  photo('PHOTO', 'Photos'),
  document('DOCUMENT', 'Other documents'),
  beforePhoto('BEFORE_PHOTO', 'Work before photos'),
  finalPhoto('FINAL_PHOTO', 'Final work photos'),
  dailyReport('DAILY_REPORT', 'Daily report'),
  purchaseBill('PURCHASE_BILL', 'Purchase bills'),
  completionCertificate('COMPLETION_CERTIFICATE', 'Signed completion certificate'),
  invoice('INVOICE', 'Invoice copy');

  const AttachmentCategory(this.api, this.label);
  final String api;
  final String label;
  static AttachmentCategory parse(String v) => values.firstWhere((s) => s.api == v);

  static const siteCategories = [photo, beforePhoto, finalPhoto, dailyReport, purchaseBill, completionCertificate];
  static const accountsCategories = [invoice, purchaseBill, document];

  static List<AttachmentCategory> uploadableBy(Role role) {
    if (role.canManageProjects) return values;
    if (role == Role.accounts) return accountsCategories;
    if (role == Role.supervisor) return siteCategories;
    return const [];
  }
}

class Attachment {
  Attachment(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'];
  String get fileName => json['fileName'];
  String get mimeType => json['mimeType'];
  int get size => json['size'] as int;
  AttachmentCategory get category => AttachmentCategory.parse(json['category']);
  DateTime get createdAt => DateTime.parse(json['createdAt']).toLocal();
  String? get uploadedById => json['uploadedById'] as String?;
  String? get uploadedByName => json['uploadedBy']?['name'] as String?;
  bool get isImage => mimeType.startsWith('image/');
}

enum PaymentStatus {
  notReceived('NOT_RECEIVED', 'Not received'),
  partial('PARTIAL', 'Partially received'),
  received('RECEIVED', 'Received');

  const PaymentStatus(this.api, this.label);
  final String api;
  final String label;
  static PaymentStatus parse(String v) => values.firstWhere((s) => s.api == v);
}

class Invoice {
  Invoice(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'];
  String get projectId => json['projectId'];
  String get invoiceNumber => json['invoiceNumber'];
  DateTime get invoiceDate => DateTime.parse(json['invoiceDate']);
  String get companyName => json['companyName'];
  String? get lpoNumber => _s(json['lpoNumber']);
  double get subtotal => _d(json['subtotal']) ?? 0;
  double get vatRate => _d(json['vatRate']) ?? 0;
  double get vatAmount => _d(json['vatAmount']) ?? 0;
  double get totalAmount => _d(json['totalAmount']) ?? 0;
  double get amountReceived => _d(json['amountReceived']) ?? 0;
  double get outstanding => totalAmount - amountReceived;
  DateTime? get sentDate => _dt(json['sentDate']);
  bool get sentByMail => json['sentByMail'] == true;
  bool get sentHardCopy => json['sentHardCopy'] == true;
  bool get sentWhatsApp => json['sentWhatsApp'] == true;
  String? get sentOtherRemarks => _s(json['sentOtherRemarks']);
  PaymentStatus get paymentStatus => PaymentStatus.parse(json['paymentStatus']);
  DateTime? get expectedPaymentDate => _dt(json['expectedPaymentDate']);
  DateTime? get followUpDate => _dt(json['followUpDate']);
  String? get remarks => _s(json['remarks']);
  String? get projectName => json['project']?['name'] as String?;
  String? get projectCode => json['project']?['code'] as String?;
  List<Map<String, dynamic>> get payments => ((json['payments'] as List?) ?? []).cast<Map<String, dynamic>>();
  List<Attachment> get attachments => ((json['attachments'] as List?) ?? []).map((a) => Attachment(a)).toList();

  bool get isOverdue {
    final d = expectedPaymentDate;
    return d != null && paymentStatus != PaymentStatus.received && d.isBefore(DateTime.now().subtract(const Duration(days: 1)));
  }
}

enum ExpenseCategory {
  material('MATERIAL', 'Material purchase'),
  labour('LABOUR', 'Labour'),
  transportation('TRANSPORTATION', 'Transportation'),
  equipmentRental('EQUIPMENT_RENTAL', 'Equipment rental'),
  other('OTHER', 'Other');

  const ExpenseCategory(this.api, this.label);
  final String api;
  final String label;
  static ExpenseCategory parse(String v) => values.firstWhere((s) => s.api == v);
}

class AppNotification {
  AppNotification(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'];
  String get type => json['type'];
  String get title => json['title'];
  String get body => json['body'];
  bool get read => json['read'] == true;
  String? get projectId => _s(json['projectId']);
  String? get noticeId => _s(json['noticeId']);
  DateTime get createdAt => DateTime.parse(json['createdAt']).toLocal();
}

enum NoticeCategory {
  general('GENERAL', 'General'),
  leave('LEAVE', 'Leave'),
  holiday('HOLIDAY', 'Holiday'),
  urgent('URGENT', 'Urgent');

  const NoticeCategory(this.api, this.label);
  final String api;
  final String label;
  static NoticeCategory parse(String? v) => NoticeCategory.values.firstWhere((c) => c.api == v, orElse: () => NoticeCategory.general);
}

/// Announcement from the Main Admin on the notice board.
class Notice {
  Notice(this.json);
  final Map<String, dynamic> json;
  String get id => json['id'];
  String get title => json['title'] ?? '';
  String get body => json['body'] ?? '';
  NoticeCategory get category => NoticeCategory.parse(json['category']);
  bool get pinned => json['pinned'] == true;
  bool get read => json['read'] == true;
  bool get expired => json['expired'] == true;
  /// Empty means everyone who signs in.
  List<Role> get audience => ((json['audience'] as List?) ?? const []).map((r) => Role.parse(r as String)).toList();
  DateTime? get expiresAt => _dt(json['expiresAt']);
  DateTime get createdAt => DateTime.parse(json['createdAt']).toLocal();
  String get authorName => (json['createdBy'] as Map?)?['name'] ?? 'Main Admin';
  /// Only sent to the Main Admin.
  int? get readCount => json['readCount'] as int?;
  String get audienceLabel => audience.isEmpty ? 'Everyone' : audience.map((r) => r.label).join(', ');
}

class Settings {
  Settings(this.json);
  final Map<String, dynamic> json;
  String get companyName => json['companyName'] ?? '';
  String get currency => json['currency'] ?? 'AED';
  double get vatRate => _d(json['vatRate']) ?? 5;
}
