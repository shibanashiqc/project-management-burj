import 'package:burj_pm/core/api_client.dart';
import 'package:burj_pm/core/format.dart';
import 'package:burj_pm/core/models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_api.dart';

void main() {
  group('roles', () {
    test('permissions match the backend rules', () {
      expect(Role.admin.canManageProjects && Role.admin.canWriteFinance, isTrue);
      expect(Role.manager.canManageProjects, isTrue);
      expect(Role.manager.seesFinance, isTrue);
      expect(Role.manager.canWriteFinance, isFalse);
      expect(Role.accounts.canWriteFinance, isTrue);
      expect(Role.accounts.canManageProjects, isFalse);
      expect(Role.supervisor.seesFinance, isFalse);
      expect(Role.supervisor.canRecordSite, isTrue);
      expect(Role.employee.canLogin, isFalse);
    });

    test('upload categories per role', () {
      expect(AttachmentCategory.uploadableBy(Role.supervisor), isNot(contains(AttachmentCategory.invoice)));
      expect(AttachmentCategory.uploadableBy(Role.accounts), contains(AttachmentCategory.invoice));
      expect(AttachmentCategory.uploadableBy(Role.employee), isEmpty);
    });
  });

  group('models', () {
    test('project parses API json', () {
      final p = Project(projectJson());
      expect(p.status, ProjectStatus.ongoing);
      expect(p.workCategory, WorkCategory.grp);
      expect(p.clientName, 'Acme LLC');
      expect(p.members.single.name, 'Worker One');
      expect(p.contractValue, 85000);
      expect(p.isOverdue, isFalse);
    });

    test('overdue only for active projects past their due date', () {
      final json = projectJson()..['expectedCompletionDate'] = '2020-01-01T00:00:00.000Z';
      expect(Project(json).isOverdue, isTrue);
      expect(Project({...json, 'status': 'COMPLETED'}).isOverdue, isFalse);
    });

    test('invoice outstanding and overdue', () {
      final i = Invoice({
        'id': 'i1', 'projectId': 'p1', 'invoiceNumber': 'INV-1', 'invoiceDate': '2026-12-01', 'companyName': 'Acme',
        'subtotal': 10000, 'vatRate': 5, 'vatAmount': 500, 'totalAmount': 10500, 'amountReceived': 4000,
        'paymentStatus': 'PARTIAL', 'expectedPaymentDate': '2020-01-01',
      });
      expect(i.outstanding, 6500);
      expect(i.isOverdue, isTrue);
    });

    test('every work category has sub categories from the spec', () {
      expect(WorkCategory.fencing.subCategories, contains('CHAINLINK FENCING'));
      expect(WorkCategory.fabrication.subCategories, contains('PARKING SHADE'));
      expect(WorkCategory.grp.subCategories, contains('SWIMMING POOL'));
    });
  });

  group('format', () {
    test('money and amounts', () {
      expect(fmtMoney(1234.5, 'AED'), 'AED 1,234.50');
      expect(parseAmount('1,250.75'), 1250.75);
      expect(parseAmount('abc'), isNull);
      expect(parseAmount(''), isNull);
    });
    test('dates and sizes', () {
      expect(apiDate(DateTime(2026, 3, 7)), '2026-03-07');
      expect(fmtSize(2048), '2 KB');
      expect(fmtDate(null), '—');
    });
  });

  group('ApiException', () {
    test('reads validation messages and close blockers', () {
      final e = DioException(
        requestOptions: RequestOptions(),
        response: Response(requestOptions: RequestOptions(), statusCode: 400, data: {
          'message': 'Project cannot be closed yet',
          'blockers': ['2 snag item(s) are still open'],
        }),
      );
      final ex = ApiException.from(e);
      expect(ex.statusCode, 400);
      expect(ex.details, ['2 snag item(s) are still open']);
    });
    test('joins list messages', () {
      final e = DioException(requestOptions: RequestOptions(), response: Response(requestOptions: RequestOptions(), statusCode: 400, data: {'message': ['a', 'b']}));
      expect(ApiException.from(e).message, 'a\nb');
    });
    test('friendly message when offline', () {
      final e = DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError);
      expect(ApiException.from(e).message, contains('Cannot reach the server'));
    });
  });
}
