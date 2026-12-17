import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../widgets/connection_status.dart';

import '../../../core/config/app_icon.dart';
import '../../../core/utils/haptics.dart';
import '../../widgets/custom_notification.dart';
import '../../widgets/settings_radio_tile.dart';
import '../../widgets/settings_card.dart';

class AppIconScreen extends StatefulWidget {
  const AppIconScreen({super.key});

  @override
  State<AppIconScreen> createState() => _AppIconScreenState();
}

class _AppIconScreenState extends State<AppIconScreen> {
  @override
  void initState() {
    super.initState();
    AppIconConfig.load();
  }

  Future<void> _select(AppIcon icon) async {
    if (!AppIconConfig.isSupported) {
      showCustomNotification(
        context,
        'Смена иконки доступна только на Android и iOS',
      );
      return;
    }
    if (AppIconConfig.current.value == icon) return;
    Haptics.selection();
    try {
      await AppIconConfig.apply(icon);
      if (!mounted) return;
      showCustomNotification(context, 'Иконка изменена на «${icon.title}»');
    } catch (e) {
      if (!mounted) return;
      final reason = e is PlatformException ? (e.message ?? e.code) : '$e';
      showCustomNotification(context, 'Не удалось сменить иконку: $reason');
    }
  }

  Future<void> _pickCustomShortcut() async {
    if (!Platform.isAndroid) {
      showCustomNotification(
        context,
        'Своя иконка из галереи доступна на Android',
      );
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (picked == null || !mounted) return;
      final ok = await AppIconConfig.pinCustomShortcut(imagePath: picked.path);
      if (!mounted) return;
      showCustomNotification(
        context,
        ok
            ? 'Запрос на добавление ярлыка отправлен лаунчеру'
            : 'Лаунчер не поддерживает добавление ярлыков',
      );
    } catch (e) {
      if (!mounted) return;
      showCustomNotification(context, 'Не удалось создать ярлык: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: ConnectionTitleBar(
        titleText: 'Иконка приложения',
        backgroundColor: cs.surface,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            SettingsPanel(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Внешний вид иконки',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppIconConfig.isSupported
                        ? 'На Android приложение закроется — лаунчер подхватит новую иконку. На iOS — мгновенно с системным диалогом.'
                        : 'Доступно только на Android и iOS',
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<AppIcon>(
                    valueListenable: AppIconConfig.current,
                    builder: (context, current, _) {
                      return Column(
                        children: [
                          for (final icon in AppIcon.values)
                            SettingsRadioTile(
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.asset(
                                  icon.previewAsset,
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              leadingGap: 16,
                              label: icon.title,
                              labelStyle: TextStyle(
                                color: cs.onSurface,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                              selected: current == icon,
                              onTap: () => _select(icon),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            if (Platform.isAndroid) ...[
              const SizedBox(height: 12),
              SettingsPanel(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Своя иконка из галереи',
                      style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Создаёт отдельный ярлык LibeNet Nebula на рабочем столе с выбранным изображением.',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _pickCustomShortcut,
                        icon: const Icon(Symbols.add_photo_alternate, size: 20),
                        label: const Text('Выбрать из галереи'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
