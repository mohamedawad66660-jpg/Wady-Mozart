import 'dart:convert';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;

enum VoiceState { connecting, listening, thinking, speaking, error, closed }

/// اتصال WebRTC مباشر بين الهاتف و OpenAI Realtime باستخدام مفتاح مؤقت.
class RealtimeClient {
  RTCPeerConnection? _pc;
  MediaStream? _mic;
  RTCDataChannel? _events;
  bool _closed = false;

  void Function(VoiceState)? onState;
  void Function(String role, String text)? onTranscript; // user | assistant
  void Function()? onChannelOpen;
  /// يُستدعى عندما يطلب النموذج تنفيذ أداة: (الاسم، الوسائط JSON، معرف الاستدعاء)
  void Function(String name, String args, String callId)? onFunctionCall;

  Future<void> connect(String ephemeralKey) async {
    onState?.call(VoiceState.connecting);
    _pc = await createPeerConnection({'sdpSemantics': 'unified-plan'});

    _mic = await navigator.mediaDevices.getUserMedia({'audio': true, 'video': false});
    for (final t in _mic!.getAudioTracks()) {
      await _pc!.addTrack(t, _mic!);
    }

    _events = await _pc!.createDataChannel('oai-events', RTCDataChannelInit());
    _events!.onMessage = (m) => _handle(m.text);
    _events!.onDataChannelState = (s) {
      if (s == RTCDataChannelState.RTCDataChannelOpen) onChannelOpen?.call();
    };

    _pc!.onConnectionState = (s) {
      if (_closed) return;
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        onState?.call(VoiceState.listening);
      } else if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        onState?.call(VoiceState.error);
      }
    };

    final offer = await _pc!.createOffer();
    await _pc!.setLocalDescription(offer);

    final res = await http.post(
      Uri.parse('https://api.openai.com/v1/realtime/calls'),
      headers: {'Authorization': 'Bearer $ephemeralKey', 'Content-Type': 'application/sdp'},
      body: offer.sdp,
    );
    if (res.statusCode >= 300) throw Exception('OpenAI ${res.statusCode}');
    await _pc!.setRemoteDescription(RTCSessionDescription(res.body, 'answer'));
    await Helper.setSpeakerphoneOn(true);
  }

  void sendJson(Map<String, dynamic> msg) {
    _events?.send(RTCDataChannelMessage(jsonEncode(msg)));
  }

  /// إرسال رسالة نصية للنموذج وطلب رد.
  void sendText(String text) {
    sendJson({
      'type': 'conversation.item.create',
      'item': {
        'type': 'message',
        'role': 'user',
        'content': [{'type': 'input_text', 'text': text}],
      },
    });
    sendJson({'type': 'response.create'});
  }

  void sendToolResult(String callId, Map<String, dynamic> result) {
    sendJson({
      'type': 'conversation.item.create',
      'item': {'type': 'function_call_output', 'call_id': callId, 'output': jsonEncode(result)},
    });
    sendJson({'type': 'response.create'});
  }

  void _handle(String raw) {
    try {
      final e = jsonDecode(raw) as Map<String, dynamic>;
      switch (e['type']) {
        case 'input_audio_buffer.speech_started':
          onState?.call(VoiceState.listening);
          break;
        case 'input_audio_buffer.speech_stopped':
          onState?.call(VoiceState.thinking);
          break;
        case 'output_audio_buffer.started':
          onState?.call(VoiceState.speaking);
          break;
        case 'output_audio_buffer.stopped':
        case 'output_audio_buffer.cleared':
          onState?.call(VoiceState.listening);
          break;
        case 'conversation.item.input_audio_transcription.completed':
          onTranscript?.call('user', (e['transcript'] ?? '').toString().trim());
          break;
        case 'response.output_audio_transcript.done':
          onTranscript?.call('assistant', (e['transcript'] ?? '').toString().trim());
          break;
        case 'response.done':
          final out = (e['response']?['output'] as List?) ?? [];
          for (final it in out) {
            if (it is Map && it['type'] == 'function_call') {
              onFunctionCall?.call(
                (it['name'] ?? '').toString(),
                (it['arguments'] ?? '{}').toString(),
                (it['call_id'] ?? '').toString(),
              );
            }
          }
          break;
      }
    } catch (_) {}
  }

  void setMuted(bool muted) {
    for (final t in _mic?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !muted;
    }
  }

  Future<void> close() async {
    _closed = true;
    await _events?.close();
    for (final t in _mic?.getTracks() ?? <MediaStreamTrack>[]) {
      await t.stop();
    }
    await _mic?.dispose();
    await _pc?.close();
    onState?.call(VoiceState.closed);
  }
}
