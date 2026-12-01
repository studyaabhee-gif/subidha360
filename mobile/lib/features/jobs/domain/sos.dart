/// Who was alerted when someone pressed SOS.
class SosResult {
  const SosResult({
    required this.teamAlerted,
    required this.contactAlerted,
    this.contactName = '',
    this.alreadyReceived = false,
  });

  factory SosResult.fromJson(Map<String, dynamic> json) => SosResult(
    teamAlerted: json['team_alerted'] as bool? ?? false,
    contactAlerted: json['contact_alerted'] as bool? ?? false,
    contactName: json['contact_name'] as String? ?? '',
    alreadyReceived: json['already_received'] as bool? ?? false,
  );

  final bool teamAlerted;
  final bool contactAlerted;
  final String contactName;

  /// The same alert was sent moments ago.
  final bool alreadyReceived;
}
