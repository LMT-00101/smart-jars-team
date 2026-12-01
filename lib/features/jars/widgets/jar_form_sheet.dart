// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/jar_style.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/jar.dart';
import '../../../shared/widgets/confirm_sheet.dart';
import '../../../shared/widgets/jar_avatar.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers.dart';

/// Opens the add (no [jar]) / edit sheet. Resolves to a message to show after
/// closing (saved / deleted), or null when cancelled.
Future<String?> showJarFormSheet(BuildContext context, {Jar? jar}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => JarFormSheet(jar: jar),
    );

/// The "add jar" sheet (editing lives in the jar sheet, see `jar_sheet.dart`).
class JarFormSheet extends StatelessWidget {
  const JarFormSheet({super.key, this.jar});

  final Jar? jar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: JarForm(
            jar: jar,
            onDone: (message) => Navigator.of(context).pop(message),
          ),
        ),
      ),
    );
  }
}

/// The add (no [jar]) / edit form of a jar: name, icon, colour, savings
/// switch, save and (when editing) delete. The ONLY place that edits a jar;
/// the caller provides the scrolling and the surrounding sheet.
class JarForm extends ConsumerStatefulWidget {
  const JarForm({
    super.key,
    this.jar,
    required this.onDone,
    this.showHeader = true,
  });

  final Jar? jar;

  /// Called with the message to show once saved / deleted.
  final ValueChanged<String> onDone;

  /// Shows the avatar + title row (hidden when the jar sheet has its own).
  final bool showHeader;

  @override
  ConsumerState<JarForm> createState() => _JarFormState();
}

class _JarFormState extends ConsumerState<JarForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late String _icon;
  late String _color;
  late bool _isSavings;
  bool _busy = false;
  String? _error;

  bool get _isEdit => widget.jar != null;

  @override
  void initState() {
    super.initState();
    final jar = widget.jar;
    _name = TextEditingController(text: jar?.name ?? '');
    _icon = jar?.icon ?? jarIconKeys.last;
    _color = jar?.color.toUpperCase() ?? jarColorPalette.first;
    _isSavings = jar?.isSavings ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String doneMessage) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) widget.onDone(doneMessage);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = S.errorMessage(e);
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = ref.read(jarsProvider.notifier);
    final jar = widget.jar;
    final name = _name.text.trim();
    await _run(
      () => jar == null
          ? controller.create(
              name: name,
              icon: _icon,
              color: _color,
              isSavings: _isSavings,
            )
          : controller.edit(
              jar.id,
              name: name == jar.name ? null : name,
              icon: _icon == jar.icon ? null : _icon,
              color: _color == jar.color.toUpperCase() ? null : _color,
              isSavings: _isSavings == jar.isSavings ? null : _isSavings,
            ),
      S.jarSaved,
    );
  }

  Future<void> _delete() async {
    final jar = widget.jar!;
    final ok = await showConfirmSheet(
      context,
      title: S.deleteJar,
      message: S.deleteJarConfirm(jar.name),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(
      () => ref.read(jarsProvider.notifier).remove(jar.id),
      S.jarDeleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final selected = jarColor(_color);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showHeader) ...[
            Row(
              children: [
                JarAvatar(icon: _icon, color: _color),
                const SizedBox(width: 12),
                Text(
                  _isEdit ? S.editJar : S.addJar,
                  style: theme.textTheme.titleLarge,
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _name,
            enabled: !_busy,
            maxLength: Validators.maxJarNameLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: S.jarName),
            validator: Validators.jarName,
          ),
          const SizedBox(height: 8),
          Text(S.jarIcon, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final key in jarIconKeys)
                ChoiceChip(
                  label: Icon(
                    jarIconData(key),
                    color: key == _icon ? selected : null,
                  ),
                  showCheckmark: false,
                  selected: key == _icon,
                  onSelected: _busy ? null : (_) => setState(() => _icon = key),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(S.jarColor, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final hex in jarColorPalette)
                _ColorDot(
                  hex: hex,
                  selected: hex == _color,
                  onTap: _busy ? null : () => setState(() => _color = hex),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(S.jarIsSavings),
            subtitle: const Text(S.jarIsSavingsHint),
            value: _isSavings,
            onChanged: _busy ? null : (v) => setState(() => _isSavings = v),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.danger),
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(label: S.save, onPressed: _save, loading: _busy),
          if (_isEdit) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: colors.danger),
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
              label: const Text(S.deleteJar),
            ),
          ],
        ],
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.hex, required this.selected, this.onTap});

  final String hex;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: jarColor(hex),
          shape: BoxShape.circle,
          border: selected
              ? Border.all(color: scheme.onSurface, width: 3)
              : null,
        ),
        child: selected ? Icon(Icons.check, color: scheme.surface) : null,
      ),
    );
  }
}
