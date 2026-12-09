import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/features/jobs/domain/receipt.dart';
import 'package:subidha360/features/jobs/presentation/receipt_screen.dart';

Receipt _receipt({required String role, bool vat = false}) => Receipt.fromJson({
  'number': 'S360-ABC',
  'issued_at': '2026-12-01T10:00:00Z',
  'role': role,
  'company': {
    'name': 'Subidha360 Pvt. Ltd.',
    'pan': '609876543',
    'vat_registered': vat,
  },
  'category_id': 1,
  'description': 'Fix the <kitchen> tap',
  'customer': 'Sita',
  'provider': 'Ram',
  'paid_paisa': 50000,
  'refunded_paisa': 0,
  'provider_paisa': 45000,
  if (role == 'provider') 'fee_paisa': 5000,
  if (vat) 'fee_ex_vat_paisa': 4425,
  if (vat) 'vat_paisa': 575,
});

void main() {
  test('customer copy shows only their own money', () {
    final lines = receiptLines(_receipt(role: 'customer'));
    expect(lines.map((l) => l.$1), isNot(contains('Service fee')));
    expect(lines.last.$2, 'Rs 500.00');
  });

  test('provider copy splits VAT out of the fee when registered', () {
    final plain = _receipt(role: 'provider');
    expect(plain.isTaxInvoice, isFalse);
    expect(receiptLines(plain).map((l) => l.$1), contains('Service fee'));

    final vat = _receipt(role: 'provider', vat: true);
    expect(vat.isTaxInvoice, isTrue);
    final labels = receiptLines(vat).map((l) => l.$1).toList();
    expect(labels, containsAll(['Service fee before VAT', 'VAT 13%']));
    expect(receiptLines(vat).last.$2, 'Rs 450.00');
  });

  test('printed page escapes what users typed', () {
    final html = receiptHtml(_receipt(role: 'customer'));
    expect(html, contains('&lt;kitchen&gt;'));
    expect(html, isNot(contains('<kitchen>')));
  });
}
