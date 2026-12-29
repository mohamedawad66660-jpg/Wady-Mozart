import 'package:flutter/material.dart';

/// يرسم شاشة من تصميم JSON قادم من السيرفر. القائمة البيضاء فقط، وأي شيء غير معروف يُتجاهل.
class SduiContext {
  final Map<String, String> vars;
  final String role;
  final void Function(Map<String, dynamic>? action) onAction;
  SduiContext({required this.vars, required this.role, required this.onAction});
}

const _icons = <String, IconData>{
  'school': Icons.school_rounded, 'mic': Icons.mic_rounded, 'star': Icons.star_rounded,
  'book': Icons.menu_book_rounded, 'settings': Icons.settings_rounded,
  'admin': Icons.admin_panel_settings_rounded, 'timer': Icons.timer_rounded,
  'trophy': Icons.emoji_events_rounded, 'home': Icons.home_rounded,
  'key': Icons.vpn_key_rounded, 'heart': Icons.favorite_rounded, 'bolt': Icons.bolt_rounded,
};

class Sdui {
  static double? _d(dynamic v) => v is num ? v.toDouble() : null;

  static Color? _color(BuildContext c, dynamic v) {
    if (v is! String) return null;
    final t = Theme.of(c);
    switch (v) {
      case 'primary': return t.colorScheme.primary;
      case 'secondary': return t.colorScheme.secondary;
      case 'surface': return t.colorScheme.surface;
      case 'text': return t.colorScheme.onSurface;
      case 'background': return t.scaffoldBackgroundColor;
    }
    if (RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(v)) {
      return Color(int.parse('FF${v.substring(1)}', radix: 16));
    }
    return null;
  }

  static Map<String, dynamic>? _action(dynamic a) =>
      a is Map ? Map<String, dynamic>.from(a) : null;

  static String _tpl(String s, SduiContext ctx) =>
      s.replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (m) => ctx.vars[m[1]] ?? '');

  static TextAlign? _ta(dynamic a) => a == 'center'
      ? TextAlign.center
      : a == 'end' ? TextAlign.end : a == 'start' ? TextAlign.start : null;

  static CrossAxisAlignment _cross(dynamic a) => a == 'center'
      ? CrossAxisAlignment.center
      : a == 'end' ? CrossAxisAlignment.end : CrossAxisAlignment.start;

  static MainAxisAlignment _main(dynamic a) => a == 'center'
      ? MainAxisAlignment.center
      : a == 'end' ? MainAxisAlignment.end : MainAxisAlignment.start;

  static Widget _box(BuildContext c, Map n, Widget w) {
    final p = _d(n['padding']);
    final bg = _color(c, n['background']);
    final r = _d(n['radius']);
    if (p == null && bg == null) return w;
    return Container(
      padding: p != null ? EdgeInsets.all(p) : null,
      decoration: BoxDecoration(color: bg, borderRadius: r != null ? BorderRadius.circular(r) : null),
      child: w,
    );
  }

  static List<Widget> _kids(BuildContext c, dynamic list, SduiContext ctx, double spacing, bool isRow) {
    final out = <Widget>[];
    final items = list is List ? list : const [];
    for (var i = 0; i < items.length; i++) {
      var k = build(c, items[i], ctx);
      final t = items[i] is Map ? items[i]['type'] : null;
      if (isRow && t != 'icon' && t != 'spacer') k = Flexible(child: k);
      out.add(k);
      if (spacing > 0 && i < items.length - 1) {
        out.add(SizedBox(width: isRow ? spacing : 0, height: isRow ? 0 : spacing));
      }
    }
    return out;
  }

  static Widget build(BuildContext c, dynamic raw, SduiContext ctx) {
    if (raw is! Map) return const SizedBox.shrink();
    final n = Map<String, dynamic>.from(raw);
    final vis = n['visibleFor'];
    if (vis is List && !vis.contains(ctx.role)) return const SizedBox.shrink();

    switch (n['type']) {
      case 'column':
        return _box(c, n, Column(
          crossAxisAlignment: _cross(n['align']),
          children: _kids(c, n['children'], ctx, _d(n['spacing']) ?? 0, false),
        ));
      case 'row':
        return _box(c, n, Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: _main(n['align']),
          children: _kids(c, n['children'], ctx, _d(n['spacing']) ?? 0, true),
        ));
      case 'text':
        final txt = Text(
          _tpl(n['text']?.toString() ?? '', ctx),
          textAlign: _ta(n['align']),
          style: TextStyle(
            fontSize: _d(n['size']),
            fontWeight: n['weight'] == 'bold' ? FontWeight.bold : null,
            color: _color(c, n['color']),
          ),
        );
        return n['align'] != null ? SizedBox(width: double.infinity, child: txt) : txt;
      case 'button':
        final act = _action(n['action']);
        final label = Text(_tpl(n['text']?.toString() ?? '', ctx));
        void tap() => ctx.onAction(act);
        final btn = n['style'] == 'outlined'
            ? OutlinedButton(onPressed: tap, child: label)
            : n['style'] == 'text'
                ? TextButton(onPressed: tap, child: label)
                : FilledButton(onPressed: tap, child: label);
        return SizedBox(width: double.infinity, child: btn);
      case 'card':
        final inner = Padding(
          padding: EdgeInsets.all(_d(n['padding']) ?? 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _kids(c, n['children'], ctx, 8, false)),
        );
        final act = _action(n['action']);
        return SizedBox(
          width: double.infinity,
          child: Card(
            margin: EdgeInsets.zero,
            color: _color(c, n['color']),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_d(n['radius']) ?? 12)),
            child: act == null ? inner : InkWell(onTap: () => ctx.onAction(act), child: inner),
          ),
        );
      case 'image':
        final url = n['url'];
        if (url is! String || !url.startsWith('https://')) return const SizedBox.shrink();
        return ClipRRect(
          borderRadius: BorderRadius.circular(_d(n['radius']) ?? 0),
          child: Image.network(url, width: double.infinity, height: _d(n['height']), fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        );
      case 'icon':
        return Icon(_icons[n['name']] ?? Icons.circle, size: _d(n['size']) ?? 24, color: _color(c, n['color']));
      case 'spacer':
        return SizedBox(height: _d(n['height']) ?? 16);
      case 'divider':
        return const Divider();
      default:
        return const SizedBox.shrink();
    }
  }
}
