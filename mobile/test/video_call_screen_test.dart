import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/core/realtime/realtime.dart';
import 'package:subidha360/core/theme/app_theme.dart';
import 'package:subidha360/features/chat/presentation/call.dart';

CallSession incoming({required bool video}) => CallSession(
  live: NoRealtime(),
  conversationId: 'conv1',
  callId: 'v1',
  peerName: 'Sita Rai',
  outgoing: false,
  video: video,
  iceServers: const [],
  onFinished: (_, _) {},
);

Future<void> show(WidgetTester tester, CallSession session) async {
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.light(), home: CallScreen(session: session)),
  );
  await tester.pump();
}

void main() {
  testWidgets('an incoming video call can be answered by voice or video', (
    tester,
  ) async {
    await show(tester, incoming(video: true));
    expect(find.text('Incoming video call'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
    expect(find.text('Voice'), findsOneWidget);
    expect(find.text('Video'), findsOneWidget);
    expect(find.text('Answer'), findsNothing);
  });

  testWidgets('an incoming voice call is answered as before', (tester) async {
    await show(tester, incoming(video: false));
    expect(find.text('Incoming call'), findsOneWidget);
    expect(find.text('Answer'), findsOneWidget);
    expect(find.text('Video'), findsNothing);
  });
}
