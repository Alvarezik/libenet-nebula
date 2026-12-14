import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/config/app_amoled.dart';
import '../../../core/config/app_chat_chrome.dart';
import '../../../core/config/app_composer_background.dart';
import '../../../core/config/app_nav_pill_style.dart';
import '../../../core/config/app_theme_mode.dart';
import '../../../core/config/app_visual_style.dart';
import 'font_settings_screen.dart';
import 'chat_background_screen.dart';
import '../../../core/config/nebula_theme_config.dart';
import '../../../core/config/nebula_theme_accessibility.dart';
import '../../design/nebula_design_tokens.dart';
import '../../widgets/custom_notification.dart';

/// Live, on-device editing. All profiles remain local unless the user explicitly
/// copies their JSON. Theme data contains no accounts, messages or credentials.
class NebulaThemeStudioScreen extends StatefulWidget {
  const NebulaThemeStudioScreen({super.key});

  @override
  State<NebulaThemeStudioScreen> createState() => _NebulaThemeStudioScreenState();
}

class _NebulaThemeStudioScreenState extends State<NebulaThemeStudioScreen> {
  late NebulaThemeProfile _profile;
  Timer? _saveTimer;
  int _tab = 0;
  Map<String, NebulaThemeProfile> _saved = {};
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _profile = NebulaThemeConfig.current.value;
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await NebulaThemeConfig.savedThemes();
    if (mounted) setState(() => _saved = saved);
  }

  void _setProfile(NebulaThemeProfile next) {
    if (!mounted) return;
    setState(() => _profile = next);
    _dirty = true;
    NebulaThemeConfig.preview(next);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 450), () {
      unawaited(NebulaThemeConfig.save(_profile));
    });
  }

  Future<void> _preset(NebulaThemePreset preset) async {
    final p = NebulaThemeProfile.fromPreset(preset);
    _setProfile(p);
    await AppThemeModeConfig.save(p.light ? AppThemeMode.light : AppThemeMode.dark);
    await AppAmoled.save(preset == NebulaThemePreset.amoled);
    await _syncGlass(p);
  }

  Future<void> _syncGlass(NebulaThemeProfile p) async {
    await AppVisualStyle.save(p.glass && !p.reduceEffects
        ? VisualStyle.liquidGlass : VisualStyle.materialYou);
    if (p.glass && !p.reduceEffects) {
      await AppChatChrome.save(ChatChromeStyle.liquidGlass);
      await AppComposerBackground.save(ComposerBackground.liquidGlass);
      await AppNavPillStyle.save(NavPillStyle.liquidGlass);
    } else {
      if (AppChatChrome.current.value == ChatChromeStyle.liquidGlass) {
        await AppChatChrome.save(ChatChromeStyle.none);
      }
      if (AppComposerBackground.current.value == ComposerBackground.liquidGlass) {
        await AppComposerBackground.save(ComposerBackground.standard);
      }
      if (AppNavPillStyle.current.value == NavPillStyle.liquidGlass) {
        await AppNavPillStyle.save(NavPillStyle.auto);
      }
    }
  }

  void _change(NebulaThemeProfile p) {
    _setProfile(p.copyWith(preset: NebulaThemePreset.custom));
  }

  void _toast(String message) {
    if (!mounted) return;
    showCustomNotification(context, message);
  }

  Future<void> _pickColor(String slot) async {
    final result = await showModalBottomSheet<Color>(
      context: context, isScrollControlled: true,
      showDragHandle: true, backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => _NebulaColorEditor(initial: _profile.colorFor(slot),
        name: _colorLabels[slot] ?? slot),
    );
    if (result != null) _change(_profile.withColor(slot, result));
  }

  Future<void> _export() async {
    await Clipboard.setData(ClipboardData(text: _profile.exportJson()));
    _toast('Тема скопирована в буфер обмена (JSON)');
  }

  Future<void> _import() async {
    final clip = await Clipboard.getData('text/plain');
    try {
      final value = NebulaThemeProfile.parse(clip?.text ?? '');
      if (!mounted) return;
      final approved = await showDialog<bool>(context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Импортировать тему?'),
          content: const Text('Локальные цвета и настройки заменятся на значения из JSON. Данные аккаунта не затрагиваются.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Импортировать')),
          ],
        ));
      if (approved == true) {
        _setProfile(value);
        await AppThemeModeConfig.save(value.light ? AppThemeMode.light : AppThemeMode.dark);
        await _syncGlass(value);
        _toast('Тема импортирована');
      }
    } catch (_) {
      _toast('Некорректная тема: нужен JSON формата Nebula v1');
    }
  }

  Future<void> _saveNamed() async {
    var proposedName = '';
    final name = await showDialog<String>(context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Сохранить свою тему'),
        content: TextField(maxLength: 36, autofocus: true,
          onChanged: (v) => proposedName = v,
          decoration: const InputDecoration(
            labelText: 'Название темы', hintText: 'Например, Ocean Glass')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, proposedName),
            child: const Text('Сохранить')),
        ],
      ));
    if (name == null) return;
    try {
      await NebulaThemeConfig.saveNamed(name, _profile);
      await _loadSaved();
      _toast('Тема сохранена локально');
    } on FormatException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _deleteNamed(String name) async {
    final approved = await showDialog<bool>(context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить тему?'), content: Text(name),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Удалить')),
        ]));
    if (approved != true) return;
    await NebulaThemeConfig.deleteNamed(name);
    await _loadSaved();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    // No accidental override of existing Appearance settings just by visiting.
    if (_dirty) unawaited(NebulaThemeConfig.save(_profile));
    super.dispose();
  }

  static const _colorLabels = <String, String>{
    'canvas': 'Фон приложения', 'panel': 'Карточки и панели',
    'raised': 'Приподнятые элементы', 'accent': 'Основной акцент',
    'glow': 'Цвет свечения', 'border': 'Рамки и разделители',
    'foreground': 'Основной текст', 'muted': 'Вторичный текст',
    'incoming': 'Входящие сообщения', 'outgoing': 'Исходящие сообщения',
    'incomingText': 'Текст входящих', 'outgoingText': 'Текст исходящих',
    'navigation': 'Панель навигации', 'composer': 'Поле ввода сообщений',
  };

  @override
  Widget build(BuildContext context) {
    final t = NebulaDesignTokens.of(context);
    final palette = _profile;
    final reducedMotion = MediaQuery.of(context).disableAnimations || palette.reduceEffects;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nebula Theme Studio'),
        actions: [
          IconButton(tooltip: 'Скопировать тему', onPressed: _export,
            icon: const Icon(Icons.ios_share_rounded)),
          IconButton(tooltip: 'Импорт из буфера', onPressed: _import,
            icon: const Icon(Icons.file_download_outlined)),
          IconButton(tooltip: 'Сохранить пресет', onPressed: _saveNamed,
            icon: const Icon(Icons.bookmark_add_outlined)),
        ],
      ),
      body: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth > 810;
        final preview = _ThemePreview(profile: palette,
          reducedMotion: reducedMotion);
        final editor = ListView(
          key: const PageStorageKey('theme_studio_editor'),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 52),
          children: [
            if (!wide) ...[preview, const SizedBox(height: 22)],
            _sectionTitle('Коллекция',
              '8 готовых вариантов. Выбери любой и меняй каждый элемент.'),
            const SizedBox(height: 14),
            SizedBox(height: 118, child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: NebulaThemePreset.values.length - 1,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                final preset = NebulaThemePreset.values[i];
                final sample = NebulaThemeProfile.fromPreset(preset);
                return _PresetCard(
                  profile: sample, selected: _profile.preset == preset,
                  onTap: () => _preset(preset));
              },
            )),
            const SizedBox(height: 22),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final section in const ['Цвета', 'Геометрия', 'Эффекты', 'Мои темы'])
                ChoiceChip(label: Text(section),
                  selected: _tab == const ['Цвета', 'Геометрия', 'Эффекты', 'Мои темы'].indexOf(section),
                  onSelected: (_) => setState(() =>
                    _tab = const ['Цвета', 'Геометрия', 'Эффекты', 'Мои темы'].indexOf(section))),
            ]),
            const SizedBox(height: 14),
            if (_tab == 0) ...[
              _sectionTitle('Все цвета', 'Выбирай готовый оттенок либо укажи HEX. Изменения сразу видны в приложении.'),
              const SizedBox(height: 8),
              for (final group in [
                ['canvas', 'panel', 'raised', 'border'],
                ['accent', 'glow', 'foreground', 'muted'],
                ['incoming', 'incomingText', 'outgoing', 'outgoingText'],
                ['navigation', 'composer'],
              ]) ...[
                Card(clipBehavior: Clip.antiAlias, child: Column(children: [
                  for (final slot in group)
                    ListTile(
                      leading: _ColorDot(color: palette.colorFor(slot)),
                      title: Text(_colorLabels[slot]!),
                      subtitle: Text(_toHex(palette.colorFor(slot))),
                      trailing: const Icon(Icons.tune_rounded),
                      onTap: () => _pickColor(slot),
                    ),
                ])),
                const SizedBox(height: 8),
              ],
              _ContrastWarning(
                profile: palette,
                onRepair: () {
                  final repaired = NebulaThemeAccessibility.repair(_profile);
                  _change(repaired);
                  final remaining = NebulaThemeAccessibility.failures(repaired);
                  _toast(remaining.isEmpty
                    ? 'Текстовые цвета приведены к контрасту 4.5:1'
                    : 'Контраст улучшен; часть сочетаний требует ручной настройки');
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.font_download_outlined),
                label: const Text('Шрифты и масштаб текста'),
                onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
                  builder: (_) => const FontSettingsScreen())),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.wallpaper_outlined),
                label: const Text('Обои конкретных чатов'),
                onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
                  builder: (_) => const ChatBackgroundScreen())),
              ),
            ] else if (_tab == 1) ...[
              _sectionTitle('Геометрия', 'Независимые радиусы, плотность и прозрачность каждого типа поверхности.'),
              _slider('Скругление карточек', palette.cardRadius, 4, 48, 0,
                (v) => _change(palette.copyWith(cardRadius: v))),
              _slider('Скругление сообщений', palette.bubbleRadius, 2, 40, 0,
                (v) => _change(palette.copyWith(bubbleRadius: v))),
              _slider('Скругление навигации', palette.navRadius, 6, 48, 0,
                (v) => _change(palette.copyWith(navRadius: v))),
              _slider('Плотность / отступы', palette.spacing, .75, 1.5, 2,
                (v) => _change(palette.copyWith(spacing: v))),
              _slider('Прозрачность панелей', palette.surfaceOpacity, .25, 1, 2,
                (v) => _change(palette.copyWith(surfaceOpacity: v))),
              _slider('Прозрачность сообщений', palette.bubbleOpacity, .35, 1, 2,
                (v) => _change(palette.copyWith(bubbleOpacity: v))),
            ] else if (_tab == 2) ...[
              _sectionTitle('Эффекты', 'Жидкое стекло, мягкий frosted blur, световые акценты и анимации.'),
              Card(child: Column(children: [
                SwitchListTile(title: const Text('Liquid Glass / Frosted'),
                  subtitle: const Text('Настоящее размытие, при поддержке GPU — преломление. На слабых устройствах обычная поверхность.'),
                  value: palette.glass,
                  onChanged: (v) { final next = palette.copyWith(glass: v);
                    _change(next); unawaited(_syncGlass(next)); }),
                SwitchListTile(title: const Text('Мягкие градиенты'),
                  value: palette.gradient,
                  onChanged: (v) => _change(palette.copyWith(gradient: v))),
                SwitchListTile(title: const Text('Экономия ресурсов'),
                  subtitle: const Text('Меньше размытия, свечения и анимаций.'),
                  value: palette.reduceEffects,
                  onChanged: (v) { final next = palette.copyWith(reduceEffects: v);
                    _change(next); unawaited(_syncGlass(next)); }),
              ])),
              _slider('Размытие стекла', palette.blur, 0, 35, 0,
                (v) => _change(palette.copyWith(blur: v))),
              _slider('Интенсивность свечения', palette.glowStrength, 0, 1, 2,
                (v) => _change(palette.copyWith(glowStrength: v))),
              _slider('Скорость анимаций', palette.motionSpeed, .5, 2, 2,
                (v) => _change(palette.copyWith(motionSpeed: v))),
            ] else ...[
              _sectionTitle('Моя коллекция', 'До 24 тем локально. Можно обмениваться темами через JSON без облака.'),
              FilledButton.tonalIcon(onPressed: _saveNamed,
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('Сохранить текущую тему')),
              const SizedBox(height: 8),
              if (_saved.isEmpty)
                const Card(child: Padding(padding: EdgeInsets.all(20),
                  child: Text('Пока нет сохранённых тем. Создай свою, затем нажми «Сохранить».'))),
              for (final entry in _saved.entries)
                Card(child: ListTile(
                  leading: _ColorDot(color: entry.value.accent),
                  title: Text(entry.key),
                  subtitle: Text(entry.value.preset.label),
                  onTap: () async { _setProfile(entry.value);
                    await AppThemeModeConfig.save(entry.value.light
                        ? AppThemeMode.light : AppThemeMode.dark);
                    await _syncGlass(entry.value); },
                  trailing: IconButton(icon: const Icon(Icons.delete_outline),
                    tooltip: 'Удалить', onPressed: () => _deleteNamed(entry.key)),
                )),
              OutlinedButton.icon(icon: const Icon(Icons.content_copy),
                onPressed: _export, label: const Text('Экспорт в JSON')),
              OutlinedButton.icon(icon: const Icon(Icons.content_paste),
                onPressed: _import, label: const Text('Импорт из буфера')),
            ],
            const SizedBox(height: 18),
            OutlinedButton.icon(
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Вернуться к Nebula Original'),
              onPressed: () => _preset(NebulaThemePreset.nebula),
            ),
            const SizedBox(height: 12),
            Text('Все настройки хранятся на устройстве. Тема не содержит токенов, контактов или переписок.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: t.muted)),
          ],
        );
        if (!wide) return editor;
        return Row(children: [
          Expanded(flex: 4, child: Padding(
            padding: const EdgeInsets.all(22),
            child: Align(alignment: Alignment.topCenter, child: preview))),
          const VerticalDivider(width: 1),
          Expanded(flex: 6, child: editor),
        ]);
      }),
    );
  }

  Widget _sectionTitle(String title, String description) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(description, style: Theme.of(context).textTheme.bodySmall),
      ]);

  Widget _slider(String title, double value, double min, double max,
    int precision, ValueChanged<double> changed) => Card(
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(title)),
            Text(value.toStringAsFixed(precision),
              style: const TextStyle(fontWeight: FontWeight.w700))]),
          Slider(min: min, max: max, value: value.clamp(min, max).toDouble(),
            onChanged: changed),
        ])));
}

String _toHex(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 34, height: 34,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle,
      border: Border.all(color: Theme.of(context).colorScheme.outline, width: 1.3)),
  );
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.profile, required this.selected, required this.onTap});
  final NebulaThemeProfile profile;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20), onTap: onTap,
    child: Container(width: 137, padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: profile.canvas, borderRadius: BorderRadius.circular(20),
        border: Border.all(color: selected ? profile.accent : profile.border,
          width: selected ? 2.5 : 1)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 32, height: 32,
            decoration: BoxDecoration(color: profile.panel,
              borderRadius: BorderRadius.circular(11)),
            child: Icon(profile.glass ? Icons.blur_on : Icons.palette_outlined,
              size: 18, color: profile.accent)),
          const Spacer(),
          if (selected) Icon(Icons.check_circle_rounded, color: profile.accent, size: 20),
        ]),
        const Spacer(),
        Text(profile.preset.label, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: profile.foreground, fontSize: 13,
            fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Row(children: [for (final c in [profile.accent, profile.glow, profile.outgoing])
          Padding(padding: const EdgeInsets.only(right: 5), child:
            Container(width: 13, height: 13,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle)))]),
      ]),
    ),
  );
}

/// The preview uses local dummy content and never contacts MAX or loads images.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.profile, required this.reducedMotion});
  final NebulaThemeProfile profile;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final duration = reducedMotion ? Duration.zero :
        Duration(milliseconds: (320 / p.motionSpeed).round());
    final text = p.foreground;
    Widget glass(Widget child, double radius) {
      if (!p.glass || reducedMotion || p.blur == 0) return child;
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(filter: ui.ImageFilter.blur(
          sigmaX: p.blur * .7, sigmaY: p.blur * .7), child: child));
    }
    Widget bubble(String message, bool outgoing) => Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: AnimatedContainer(duration: duration, constraints: const BoxConstraints(maxWidth: 244),
        margin: EdgeInsets.only(bottom: 12 * p.spacing),
        padding: EdgeInsets.all(13 * p.spacing),
        decoration: BoxDecoration(
          color: (outgoing ? p.outgoing : p.incoming).withValues(alpha: p.bubbleOpacity),
          border: Border.all(color: p.border.withValues(alpha: .5)),
          borderRadius: BorderRadius.circular(p.bubbleRadius)),
        child: Text(message, style: TextStyle(fontSize: 13,
          color: outgoing ? p.outgoingText : p.incomingText))));
    return RepaintBoundary(
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 370),
        child: Container(padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(color: p.accent.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(35),
            border: Border.all(color: p.glow.withValues(alpha: .45), width: 1.5)),
          child: AnimatedContainer(duration: duration, height: 420,
            decoration: BoxDecoration(color: p.canvas,
              borderRadius: BorderRadius.circular(30)),
            child: ClipRRect(borderRadius: BorderRadius.circular(30),
              child: Column(children: [
                glass(Container(color: p.panel.withValues(alpha: p.surfaceOpacity),
                  padding: const EdgeInsets.fromLTRB(16, 17, 16, 15),
                  child: Row(children: [
                    CircleAvatar(radius: 18, backgroundColor: p.accent.withValues(alpha: .25),
                      child: Icon(Icons.auto_awesome, color: p.accent, size: 19)),
                    const SizedBox(width: 11),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Nebula Preview', style: TextStyle(color: text,
                        fontWeight: FontWeight.w800)),
                      Text('в сети · демонстрация',
                        style: TextStyle(color: p.muted, fontSize: 11)),
                    ])),
                    Icon(Icons.more_horiz_rounded, color: p.muted),
                  ])), p.cardRadius),
                Expanded(child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(gradient: p.gradient
                    ? LinearGradient(begin: Alignment.topLeft,
                        end: Alignment.bottomRight, colors: [
                          p.canvas, Color.lerp(p.canvas, p.accent, .12)!, p.canvas])
                    : null),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                    child: Column(children: [
                      Text('СЕГОДНЯ', style: TextStyle(fontSize: 10, color: p.muted)),
                      const SizedBox(height: 10),
                      bubble('Смотри, какую тему я собрал 👀', false),
                      bubble('LibeNet Nebula · Liquid Glass ✨', true),
                      bubble('Каждый цвет и радиус можно настроить.', false),
                    ]),
                  ),
                )),
                glass(Container(margin: const EdgeInsets.fromLTRB(12, 2, 12, 9),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: p.composer.withValues(alpha: p.surfaceOpacity),
                    borderRadius: BorderRadius.circular(p.cardRadius),
                    border: Border.all(color: p.border)),
                  child: Row(children: [
                    Icon(Icons.add_circle_outline, color: p.accent, size: 20),
                    const SizedBox(width: 11),
                    Expanded(child: Text('Сообщение...',
                      style: TextStyle(color: p.muted, fontSize: 12))),
                    Icon(Icons.mic_none_rounded, color: p.accent, size: 20),
                  ])), p.cardRadius),
                glass(Container(margin: const EdgeInsets.fromLTRB(52, 0, 52, 16),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: p.navigation.withValues(alpha: p.surfaceOpacity),
                    borderRadius: BorderRadius.circular(p.navRadius),
                    border: Border.all(color: p.border)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    Icon(Icons.chat_bubble_rounded, color: p.accent, size: 18),
                    Icon(Icons.call_outlined, color: p.muted, size: 18),
                    Icon(Icons.settings_outlined, color: p.muted, size: 18),
                  ])), p.navRadius),
              ])),
            ),
          ),
        )),
    );
  }
}

class _NebulaColorEditor extends StatefulWidget {
  const _NebulaColorEditor({required this.initial, required this.name});
  final Color initial;
  final String name;
  @override
  State<_NebulaColorEditor> createState() => _NebulaColorEditorState();
}

class _NebulaColorEditorState extends State<_NebulaColorEditor> {
  late HSVColor _hsv;
  late final TextEditingController _hex;
  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initial);
    _hex = TextEditingController(text: _toHex(widget.initial));
  }
  @override
  void dispose() { _hex.dispose(); super.dispose(); }
  void _change(HSVColor color) { setState(() => _hsv = color);
    _hex.text = _toHex(color.toColor()); }
  bool _parseHex() {
    var raw = _hex.text.trim().replaceAll('#', '');
    if (raw.length == 6) raw = 'FF$raw';
    if (!RegExp(r'^[0-9A-Fa-f]{8}$').hasMatch(raw)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Введите HEX: #RRGGBB')));
      return false;
    }
    _change(HSVColor.fromColor(Color(int.parse(raw, radix: 16))));
    return true;
  }
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(
      22, 8, 22, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        Container(height: 54, decoration: BoxDecoration(color: _hsv.toColor(),
          borderRadius: BorderRadius.circular(16))),
        const SizedBox(height: 16),
        TextField(controller: _hex, textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(labelText: 'HEX #RRGGBB',
            suffixIcon: IconButton(onPressed: _parseHex, icon: const Icon(Icons.check))),
          onSubmitted: (_) => _parseHex()),
        const SizedBox(height: 12),
        Text('Оттенок ${_hsv.hue.round()}°'),
        Slider(min: 0, max: 360, value: _hsv.hue,
          onChanged: (v) => _change(_hsv.withHue(v))),
        const Text('Насыщенность'),
        Slider(value: _hsv.saturation,
          onChanged: (v) => _change(_hsv.withSaturation(v))),
        const Text('Яркость'),
        Slider(value: _hsv.value,
          onChanged: (v) => _change(_hsv.withValue(v))),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final color in const [Color(0xFF00DCCE), Color(0xFF4EFFF0),
            Color(0xFF9E84FC), Color(0xFFFF8DC9), Color(0xFFFFAA6B),
            Color(0xFFE7F7FF), Color(0xFF06151D), Color(0xFF000000)])
            InkWell(onTap: () => _change(HSVColor.fromColor(color)),
              child: _ColorDot(color: color)),
        ]),
        const SizedBox(height: 18),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: () { if (_parseHex()) Navigator.pop(context, _hsv.toColor()); },
          child: const Text('Применить цвет'))),
      ]),
    ));
}

/// Explicit review: never alter custom colors without a user action.
class _ContrastWarning extends StatelessWidget {
  const _ContrastWarning({required this.profile, required this.onRepair});
  final NebulaThemeProfile profile;
  final VoidCallback onRepair;

  @override
  Widget build(BuildContext context) {
    final failures = NebulaThemeAccessibility.failures(profile);
    return Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(failures.isEmpty ? Icons.verified_outlined : Icons.visibility_outlined,
            color: failures.isEmpty ? Colors.green : Theme.of(context).colorScheme.error),
          const SizedBox(width: 10),
          Expanded(child: Text(failures.isEmpty
            ? 'Читаемость: 4.5:1 или выше'
            : 'Низкий контраст в ${failures.length} сочетаниях',
            style: Theme.of(context).textTheme.titleSmall)),
        ]),
        if (failures.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final entry in failures.entries)
            Padding(padding: const EdgeInsets.only(bottom: 3),
              child: Text('${entry.key}: ${entry.value.toStringAsFixed(2)}:1')),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.auto_fix_high_outlined),
            label: const Text('Улучшить читаемость'),
            onPressed: onRepair,
          ),
        ] else const Padding(padding: EdgeInsets.only(top: 6),
          child: Text('Цвета проверены на непрозрачных поверхностях. Стекло требует отдельной проверки на устройстве.')),
      ]),
    ));
  }
}
