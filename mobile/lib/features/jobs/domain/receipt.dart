/// A receipt for a settled job, worked out by the server from the ledger.
class Receipt {
  const Receipt({
    required this.number,
    required this.issuedAt,
    required this.isProviderCopy,
    required this.companyName,
    required this.pan,
    required this.registrationNo,
    required this.address,
    required this.email,
    required this.vatRegistered,
    required this.categoryId,
    required this.description,
    required this.customer,
    required this.provider,
    required this.paidPaisa,
    required this.refundedPaisa,
    required this.providerPaisa,
    required this.feePaisa,
    required this.feeExVatPaisa,
    required this.vatPaisa,
  });

  factory Receipt.fromJson(Map<String, dynamic> j) {
    final c = (j['company'] as Map<String, dynamic>?) ?? const {};
    int paisa(String key) => (j[key] as num?)?.toInt() ?? 0;
    return Receipt(
      number: j['number'] as String? ?? '',
      issuedAt: DateTime.parse(j['issued_at'] as String).toLocal(),
      isProviderCopy: j['role'] == 'provider',
      companyName: c['name'] as String? ?? '',
      pan: c['pan'] as String? ?? '',
      registrationNo: c['registration_no'] as String? ?? '',
      address: c['address'] as String? ?? '',
      email: c['email'] as String? ?? '',
      vatRegistered: c['vat_registered'] as bool? ?? false,
      categoryId: (j['category_id'] as num?)?.toInt() ?? 0,
      description: j['description'] as String? ?? '',
      customer: j['customer'] as String? ?? '',
      provider: j['provider'] as String? ?? '',
      paidPaisa: paisa('paid_paisa'),
      refundedPaisa: paisa('refunded_paisa'),
      providerPaisa: paisa('provider_paisa'),
      feePaisa: paisa('fee_paisa'),
      feeExVatPaisa: paisa('fee_ex_vat_paisa'),
      vatPaisa: paisa('vat_paisa'),
    );
  }

  final String number;
  final DateTime issuedAt;
  final bool isProviderCopy;
  final String companyName;
  final String pan;
  final String registrationNo;
  final String address;
  final String email;
  final bool vatRegistered;
  final int categoryId;
  final String description;
  final String customer;
  final String provider;
  final int paidPaisa;
  final int refundedPaisa;
  final int providerPaisa;
  final int feePaisa;
  final int feeExVatPaisa;
  final int vatPaisa;

  /// What the job cost the customer, after any refund.
  int get chargedPaisa => paidPaisa - refundedPaisa;

  /// The provider's copy doubles as the tax invoice for the service fee.
  bool get isTaxInvoice => isProviderCopy && vatRegistered && feePaisa > 0;
}
