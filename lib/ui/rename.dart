import 'package:flutter/material.dart';

import '../l10n/gen/strings.dart';
import '../theme/tokens.dart';
import 'panel.dart';
import 'save_bar.dart';
import 'toast.dart';

/// Asks for a new name and nothing else. [shown] is what it is called now,
/// [name] only what the user called it.
void showRename(
  BuildContext context, {
  required String? name,
  required String shown,
  required int longest,
  required Future<void> Function(String name) save,
}) => showPanel<void>(
  context,
  (_) => _Rename(name: name, shown: shown, longest: longest, save: save),
  maxHeight: 280,
);

class _Rename extends StatefulWidget {
  const _Rename({
    required this.name,
    required this.shown,
    required this.longest,
    required this.save,
  });

  final String? name;
  final String shown;
  final int longest;
  final Future<void> Function(String name) save;

  @override
  State<_Rename> createState() => _RenameState();
}

class _RenameState extends State<_Rename> {
  late final _name = TextEditingController(text: widget.name);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _ready => _name.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (_saving || !_ready) return;
    _saving = true;
    final s = Strings.of(context);
    try {
      await widget.save(_name.text.trim());
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PanelHeader(
        title: Strings.of(context).rename,
        onClose: () => Navigator.pop(context),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(Space.m),
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: widget.longest,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              onEditingComplete: _save,
              decoration: InputDecoration(
                counterText: '',
                hintText: widget.shown,
              ),
            ),
          ],
        ),
      ),
      SaveBar(onSave: _ready ? _save : null),
    ],
  );
}
