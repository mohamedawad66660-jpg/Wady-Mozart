import 'package:flutter/material.dart';

enum TutorMood { happy, focused, concerned, sleepy }

/// شخصية كرتونية بسيطة (بدون صور أو إضافات جديدة) تمثّل «المعلم الذكي» بصرياً،
/// وتتغيّر تعابيرها حسب حالة الطالب. الكلام الفعلي يبقى في المحادثة الصوتية الحقيقية؛
/// هنا فقط تعبير ظاهر مع نص الملاحظة، ولا علاقة له بإخفاء أو إظهار الكاميرا.
class TutorAvatar extends StatefulWidget {
  final TutorMood mood;
  final String? speech;
  const TutorAvatar({super.key, required this.mood, this.speech});

  @override
  State<TutorAvatar> createState() => _TutorAvatarState();
}

class _TutorAvatarState extends State<TutorAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  Color _bg(ColorScheme cs) => switch (widget.mood) {
        TutorMood.happy => Colors.green.shade300,
        TutorMood.focused => cs.primary,
        TutorMood.concerned => Colors.orange.shade400,
        TutorMood.sleepy => Colors.blueGrey.shade300,
      };

  String _emoji() => switch (widget.mood) {
        TutorMood.happy => '😄',
        TutorMood.focused => '🙂',
        TutorMood.concerned => '😟',
        TutorMood.sleepy => '🥱',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.scale(scale: 1 + (widget.speech != null ? _c.value * 0.04 : 0), child: child),
        child: CircleAvatar(radius: 46, backgroundColor: _bg(cs), child: Text(_emoji(), style: const TextStyle(fontSize: 42))),
      ),
      if (widget.speech != null) ...[
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: DecoratedBox(
            decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(widget.speech!, textAlign: TextAlign.center),
            ),
          ),
        ),
      ],
    ]);
  }
}
