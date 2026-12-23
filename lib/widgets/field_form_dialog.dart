import 'dart:io';

import 'package:flutter/material.dart';

import '../models/field_model.dart';
import '../theme/app_theme.dart';

typedef FieldFormResult = ({String name, String address, String? imagePath});

/// "Nuovo campo" / "Modifica campo": stesso dialog, precompilato se c'è
/// [initial]. Restituisce un [FieldFormResult], o null se annullato.
class FieldFormDialog extends StatefulWidget {
  const FieldFormDialog({super.key, required this.pickImage, this.initial});

  final FieldModel? initial;

  /// Sceglie una foto e la copia nella cartella dell'app; ne torna il path.
  final Future<String?> Function() pickImage;

  @override
  State<FieldFormDialog> createState() => _FieldFormDialogState();
}

class _FieldFormDialogState extends State<FieldFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _address = TextEditingController(text: widget.initial?.address);
  late String? _imagePath = widget.initial?.imagePath;

  bool get _isEdit => widget.initial != null;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final path = await widget.pickImage();
    if (path != null && mounted) setState(() => _imagePath = path);
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop<FieldFormResult>(context, (
      name: _name.text.trim(),
      address: _address.text.trim(),
      imagePath: _imagePath,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final accent = _isEdit ? AppTheme.accentGold : AppTheme.accentGreen;
    final textStyle = TextStyle(
        color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w700);
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppTheme.border),
      ),
      title: FifaLabel(_isEdit ? 'Modifica Campo' : 'Nuovo Campo',
          color: accent, fontSize: 11),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PhotoPicker(path: _imagePath, accent: accent, onTap: _pick),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('field_name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  style: textStyle,
                  decoration: InputDecoration(
                    labelText: 'NOME CAMPO',
                    hintText: 'es. Campo comunale',
                    prefixIcon: Icon(Icons.stadium_rounded,
                        color: AppTheme.textMuted, size: 18),
                  ),
                  autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Scrivi il nome del campo'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('field_address'),
                  controller: _address,
                  textCapitalization: TextCapitalization.words,
                  style: textStyle,
                  decoration: InputDecoration(
                    labelText: 'INDIRIZZO',
                    hintText: 'es. Via Roma 10, Milano',
                    prefixIcon: Icon(Icons.location_on_rounded,
                        color: AppTheme.textMuted, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: FifaLabel('Annulla', color: AppTheme.textSecondary),
        ),
        ElevatedButton(
          style: _isEdit
              ? ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentGold,
                  foregroundColor: Colors.black,
                )
              : null,
          onPressed: _confirm,
          child: Text(_isEdit ? 'SALVA' : 'AGGIUNGI'),
        ),
      ],
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker(
      {required this.path, required this.accent, required this.onTap});

  final String? path;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final path = this.path;
    final hasPhoto = path != null && File(path).existsSync();
    return Semantics(
      button: true,
      label: hasPhoto ? 'Cambia foto' : 'Aggiungi foto',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 130,
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppTheme.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border:
                Border.all(color: accent.withValues(alpha: 0.3), width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: hasPhoto
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(File(path), fit: BoxFit.cover),
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        child:
                            Icon(Icons.edit_rounded, color: accent, size: 14),
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_photo_alternate_rounded,
                        color: accent.withValues(alpha: 0.6), size: 36),
                    const SizedBox(height: 8),
                    FifaLabel('Aggiungi Foto',
                        color: AppTheme.textMuted, fontSize: 9),
                  ],
                ),
        ),
      ),
    );
  }
}
