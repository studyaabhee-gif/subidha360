import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:subidha360/core/network/api_exception.dart';
import 'package:subidha360/core/realtime/realtime.dart';
import 'package:subidha360/features/auth/domain/user.dart';
import 'package:subidha360/features/auth/providers/auth_controller.dart';
import 'package:subidha360/features/chat/data/chat_repository.dart';
import 'package:subidha360/features/chat/domain/chat_models.dart';
import 'package:subidha360/features/chat/providers/chat_providers.dart';

class MockChats extends Mock implements ChatRepository {}

class FakeAuth extends AuthController {
  @override
  Future<User?> build() async => const User(
    id: 'me',
    phoneNumber: '+9779812345678',
    hasProviderProfile: false,
  );
}

final _at = DateTime.utc(2026, 12, 1, 10);

ChatMessage msg(String id, String sender, String body, {int min = 0}) =>
    ChatMessage(
      id: id,
      convId: 'c1',
      senderId: sender,
      body: body,
      createdAt: _at.add(Duration(minutes: min)),
    );

Map<String, dynamic> wire(ChatMessage m) =>
    Map<String, dynamic>.from(m.toJson())
      ..['call'] = m.callInfo?.toJson()
      ..['reply_to'] = m.replyTo?.toJson();

void main() {
  late MockChats repo;
  late NoRealtime live;
  late ProviderContainer c;

  setUp(() async {
    repo = MockChats();
    live = NoRealtime();
    when(() => repo.messages('c1')).thenAnswer(
      (_) async => ChatPage(
        conversation: const Conversation(
          id: 'c1',
          other: ChatPerson(id: 'p', name: 'Ram'),
          canSend: true,
        ),
        messages: [
          msg('1', 'p', 'Bring a ladder?'),
          msg('2', 'me', 'Yes', min: 1),
        ],
      ),
    );
    when(() => repo.markRead('c1')).thenAnswer((_) async {});
    c = ProviderContainer(
      overrides: [
        realtimeProvider.overrideWithValue(live),
        chatRepositoryProvider.overrideWithValue(repo),
        authControllerProvider.overrideWith(FakeAuth.new),
      ],
    );
    addTearDown(c.dispose);
    c.listen(chatControllerProvider('c1'), (_, _) {});
    await c.read(authControllerProvider.future);
    await c.read(chatControllerProvider('c1').future);
  });

  ChatController chat() => c.read(chatControllerProvider('c1').notifier);
  ChatState state() => c.read(chatControllerProvider('c1')).value!;

  test('a reply sends the quoted message and clears the reply', () async {
    String? sentReplyTo;
    when(
      () => repo.send(
        'c1',
        kind: any(named: 'kind'),
        body: any(named: 'body'),
        replyTo: any(named: 'replyTo'),
        clientId: any(named: 'clientId'),
      ),
    ).thenAnswer((inv) async {
      sentReplyTo = inv.namedArguments[#replyTo] as String?;
      return msg('3', 'me', 'On my way', min: 2).copyWith(
        replyTo: const ChatQuote(
          id: '1',
          senderId: 'p',
          text: 'Bring a ladder?',
        ),
      );
    });

    chat().replyTo(state().messages.first);
    expect(state().replyingTo?.id, '1');
    final sending = chat().sendText('On my way');
    // The reply shows its quote while it is still on the way.
    final pending = state().messages.last;
    expect(pending.replyTo?.text, 'Bring a ladder?');
    expect(state().replyingTo, isNull);
    await sending;
    expect(sentReplyTo, '1');

    // The next message is an ordinary one.
    await chat().sendText('See you');
    expect(sentReplyTo, isNull);
  });

  test(
    'editing or deleting a message updates the replies quoting it',
    () async {
      live.emit(
        RealtimeEvent('chat.message', {
          'conv_id': 'c1',
          'message': wire(
            msg('3', 'p', 'Is 10 ok?', min: 2).copyWith(
              replyTo: const ChatQuote(id: '2', senderId: 'me', text: 'Yes'),
            ),
          ),
        }),
      );
      await Future<void>.delayed(Duration.zero);
      live.emit(
        RealtimeEvent('chat.updated', {
          'conv_id': 'c1',
          'message': wire(
            msg('2', 'me', 'Yes, a tall one', min: 1).copyWith(editedAt: _at),
          ),
        }),
      );
      await Future<void>.delayed(Duration.zero);
      expect(state().messages.last.replyTo?.text, 'Yes, a tall one');

      live.emit(
        RealtimeEvent('chat.updated', {
          'conv_id': 'c1',
          'message': wire(msg('2', 'me', '', min: 1).copyWith(deletedAt: _at)),
        }),
      );
      await Future<void>.delayed(Duration.zero);
      final quote = state().messages.last.replyTo!;
      expect(quote.deleted, isTrue);
      expect(quote.text, isEmpty);
    },
  );

  test('a reaction shows at once and goes back if refused', () async {
    when(() => repo.react('c1', '1', '👍')).thenAnswer(
      (_) async =>
          msg('1', 'p', 'Bring a ladder?').copyWith(reactions: {'me': '👍'}),
    );
    await chat().react(state().messages.first, '👍');
    expect(state().messages.first.reactions, {'me': '👍'});

    when(() => repo.react('c1', '1', '❤️')).thenThrow(
      const ApiException(status: 409, code: 'chat_closed', message: 'closed'),
    );
    await expectLater(
      chat().react(state().messages.first, '❤️'),
      throwsA(isA<ApiException>()),
    );
    expect(state().messages.first.reactions, {'me': '👍'});

    when(() => repo.react('c1', '1', null))
        .thenAnswer((_) async => msg('1', 'p', 'Bring a ladder?'));
    await chat().react(state().messages.first, null);
    expect(state().messages.first.reactions, isEmpty);
  });

  test('online status follows presence and activity', () async {
    expect(state().conversation.otherOnline, isFalse);
    live.emit(
      const RealtimeEvent('presence', {'user_id': 'p', 'online': true}),
    );
    await Future<void>.delayed(Duration.zero);
    expect(state().conversation.otherOnline, isTrue);

    // Someone else's presence is not this chat's business.
    live.emit(
      const RealtimeEvent('presence', {'user_id': 'x', 'online': false}),
    );
    await Future<void>.delayed(Duration.zero);
    expect(state().conversation.otherOnline, isTrue);

    live.emit(
      const RealtimeEvent('presence', {'user_id': 'p', 'online': false}),
    );
    await Future<void>.delayed(Duration.zero);
    expect(state().conversation.otherOnline, isFalse);

    // Typing means they are here.
    live.emit(
      const RealtimeEvent('chat.typing', {'conv_id': 'c1', 'user_id': 'p'}),
    );
    await Future<void>.delayed(Duration.zero);
    expect(state().conversation.otherOnline, isTrue);
  });
}
