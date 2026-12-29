import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/api.dart';
import '../services/realtime_client.dart';

class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key});
  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> {
  final _client = RealtimeClient();
  final _lines = <(String, String)>[];
  VoiceState _state = VoiceState.connecting;
  bool _muted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _client.onState = (s) { if (mounted) setState(() => _state = s); };
    _client.onTranscript = (role, text) {
      if (mounted && text.isNotEmpty) setState(() => _lines.add((role, text)));
    };
    _start();
  }

  Future<void> _start() async {
    try {
      final mic = await Permission.microphone.request();
      if (!mic.isGranted) {
        setState(() { _state = VoiceState.error; _error = 'يلزم السماح باستخدام المايكروفون.'; });
        return;
      }
      final key = await Api.realtimeKey();
      await _client.connect(key);
    } catch (e) {
      if (mounted) setState(() { _state = VoiceState.error; _error = e is NoAccessException ? 'تحتاج كود هدية لتفعيل المحادثة. أدخله من الشاشة الرئيسية.' : 'تعذر بدء المحادثة. تأكد من الاتصال وحاول مجدداً.'; });
    }
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  String get _label => switch (_state) {
        VoiceState.connecting => 'جاري الاتصال...',
        VoiceState.listening => 'أسمعك، تفضل',
        VoiceState.thinking => 'بفكر...',
        VoiceState.speaking => 'المعلم يتحدث',
        VoiceState.error => _error ?? 'حدث خطأ',
        VoiceState.closed => 'انتهت المحادثة',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final active = _state == VoiceState.speaking;
    return Scaffold(
      appBar: AppBar(title: const Text('المعلم الذكي')),
      body: SafeArea(
        child: Column(children: [
          const SizedBox(height: 24),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: active ? 150 : 120,
            height: active ? 150 : 120,
            decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary.withOpacity(active ? 0.9 : 0.5)),
            child: Icon(_state == VoiceState.error ? Icons.error_outline : Icons.graphic_eq_rounded, size: 56, color: Colors.white),
          ),
          const SizedBox(height: 16),
          Text(_label, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _lines.length,
              itemBuilder: (_, i) {
                final (role, text) = _lines[i];
                final me = role == 'user';
                return Align(
                  alignment: me ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                    decoration: BoxDecoration(
                      color: me ? cs.primary.withOpacity(0.25) : cs.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(text),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton.filledTonal(
                iconSize: 32,
                onPressed: _state == VoiceState.error ? null : () { setState(() => _muted = !_muted); _client.setMuted(_muted); },
                icon: Icon(_muted ? Icons.mic_off : Icons.mic),
              ),
              const SizedBox(width: 24),
              IconButton.filled(
                iconSize: 32,
                style: IconButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.call_end),
              ),
              if (_state == VoiceState.error) ...[
                const SizedBox(width: 24),
                IconButton.filledTonal(iconSize: 32, onPressed: () { setState(() { _state = VoiceState.connecting; _error = null; }); _start(); }, icon: const Icon(Icons.refresh)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
