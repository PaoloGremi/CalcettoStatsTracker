import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../theme/app_theme.dart';

/// Distanza in due caselle, chilometri e metri: niente virgole da indovinare.
class DistanceField extends StatefulWidget {
  const DistanceField({super.key, this.initialKm, required this.onChanged});

  final double? initialKm;

  /// Distanza in km, null se le caselle sono vuote o a zero.
  final ValueChanged<double?> onChanged;

  @override
  State<DistanceField> createState() => _DistanceFieldState();
}

class _DistanceFieldState extends State<DistanceField> {
  late final TextEditingController _km;
  late final TextEditingController _meters;
  final _metersFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final total = ((widget.initialKm ?? 0) * 1000).round();
    _km = TextEditingController(text: _orEmpty(total ~/ 1000));
    _meters = TextEditingController(text: _orEmpty(total % 1000));
  }

  @override
  void dispose() {
    _km.dispose();
    _meters.dispose();
    _metersFocus.dispose();
    super.dispose();
  }

  double? get _value {
    final total = _number(_km) * 1000 + _number(_meters);
    return total == 0 ? null : total / 1000;
  }

  @override
  Widget build(BuildContext context) => _UnitForm(
        title: 'Distanza',
        validator: () => _value == null ? 'Scrivi la distanza' : null,
        boxes: (changed) {
          void onChanged(String _) {
            changed();
            widget.onChanged(_value);
          }

          return [
            _UnitBox(
              key: const Key('km_field'),
              controller: _km,
              unit: 'km',
              semanticLabel: 'Distanza, chilometri',
              maxDigits: 3,
              nextFocus: _metersFocus,
              onChanged: onChanged,
            ),
            _UnitBox(
              key: const Key('m_field'),
              controller: _meters,
              focusNode: _metersFocus,
              unit: 'm',
              semanticLabel: 'Distanza, metri',
              maxDigits: 3,
              onChanged: onChanged,
            ),
          ];
        },
      );
}

/// Tempo in tre caselle: ore, minuti e secondi. Segue [seconds] quando
/// cambia da fuori (es. dallo slider del passo).
class DurationField extends StatefulWidget {
  const DurationField({
    super.key,
    required this.title,
    required this.seconds,
    required this.onChanged,
    this.readOnly = false,
  });

  final String title;
  final int? seconds;

  /// Tempo in secondi, null se vuoto, a zero o non valido.
  final ValueChanged<int?> onChanged;
  final bool readOnly;

  @override
  State<DurationField> createState() => _DurationFieldState();
}

class _DurationFieldState extends State<DurationField> {
  final _hours = TextEditingController();
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  final _minutesFocus = FocusNode();
  final _secondsFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _write(widget.seconds);
    _minutesFocus.addListener(_carryMinutes);
  }

  @override
  void didUpdateWidget(DurationField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Solo se il valore arriva da fuori: riscrivere quello appena digitato
    // sposterebbe il cursore e trasformerebbe le cifre sotto le dita.
    if (widget.seconds != oldWidget.seconds && widget.seconds != _value) {
      _write(widget.seconds);
    }
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _seconds.dispose();
    _minutesFocus.dispose();
    _secondsFocus.dispose();
    super.dispose();
  }

  bool get _secondsTooHigh => _number(_seconds) > 59;

  int? get _value {
    if (_secondsTooHigh) return null;
    final total =
        _number(_hours) * 3600 + _number(_minutes) * 60 + _number(_seconds);
    return total == 0 ? null : total;
  }

  void _write(int? total) {
    final t = total ?? 0;
    _hours.text = _orEmpty(t ~/ 3600);
    _minutes.text = _orEmpty(t % 3600 ~/ 60);
    _seconds.text = _orEmpty(t % 60);
  }

  /// All'uscita dalla casella 90 minuti diventano 1 h 30 min.
  void _carryMinutes() {
    final minutes = _number(_minutes);
    if (_minutesFocus.hasFocus || minutes < 60) return;
    _hours.text = '${_number(_hours) + minutes ~/ 60}';
    _minutes.text = _orEmpty(minutes % 60);
  }

  @override
  Widget build(BuildContext context) => _UnitForm(
        title: widget.title,
        liveError: () => _secondsTooHigh ? 'I secondi vanno da 0 a 59' : null,
        validator: () => _value == null ? 'Scrivi il tempo' : null,
        boxes: (changed) {
          void onChanged(String _) {
            changed();
            widget.onChanged(_value);
          }

          return [
            _UnitBox(
              key: const Key('h_field'),
              controller: _hours,
              unit: 'h',
              semanticLabel: '${widget.title}, ore',
              maxDigits: 2,
              readOnly: widget.readOnly,
              nextFocus: _minutesFocus,
              onChanged: onChanged,
            ),
            _UnitBox(
              key: const Key('min_field'),
              controller: _minutes,
              focusNode: _minutesFocus,
              unit: 'min',
              semanticLabel: '${widget.title}, minuti',
              maxDigits: 2,
              readOnly: widget.readOnly,
              nextFocus: _secondsFocus,
              advanceWhenFull: true,
              onChanged: onChanged,
            ),
            _UnitBox(
              key: const Key('s_field'),
              controller: _seconds,
              focusNode: _secondsFocus,
              unit: 's',
              semanticLabel: '${widget.title}, secondi',
              maxDigits: 2,
              readOnly: widget.readOnly,
              hasError: _secondsTooHigh,
              onChanged: onChanged,
            ),
          ];
        },
      );
}

int _number(TextEditingController c) => int.tryParse(c.text) ?? 0;

String _orEmpty(int n) => n == 0 ? '' : '$n';

/// Titolo, caselle affiancate ed errore, agganciati al Form della pagina.
class _UnitForm extends StatelessWidget {
  const _UnitForm({
    required this.title,
    required this.validator,
    required this.boxes,
    this.liveError,
  });

  final String title;
  final String? Function() validator;

  /// Errore da mostrare mentre si scrive, senza aspettare il salvataggio.
  final String? Function()? liveError;

  /// Costruisce le caselle; ognuna chiama `changed` quando cambia.
  final List<Widget> Function(VoidCallback changed) boxes;

  @override
  Widget build(BuildContext context) => FormField<void>(
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        validator: (_) => liveError?.call() ?? validator(),
        builder: (field) {
          final error = liveError?.call() ?? field.errorText;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style:
                      TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),
              _BoxRow(children: boxes(() => field.didChange(null))),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(error,
                        style:
                            TextStyle(color: AppTheme.accentRed, fontSize: 12)),
                  ),
                ),
            ],
          );
        },
      );
}

/// Caselle affiancate finché ci stanno, altrimenti una sotto l'altra.
class _BoxRow extends StatelessWidget {
  const _BoxRow({required this.children});

  static const _gap = 12.0;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // Due cifre più l'unità, alla dimensione di testo scelta sul telefono.
    final boxWidth = MediaQuery.textScalerOf(context).scale(56) + 26;
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed =
            boxWidth * children.length + _gap * (children.length - 1);
        if (needed > constraints.maxWidth) {
          return Column(spacing: _gap, children: children);
        }
        return Row(
          spacing: _gap,
          children: [for (final c in children) Expanded(child: c)],
        );
      },
    );
  }
}

/// Una casella numerica con la sua unità a destra.
class _UnitBox extends StatefulWidget {
  const _UnitBox({
    super.key,
    required this.controller,
    required this.unit,
    required this.semanticLabel,
    required this.maxDigits,
    required this.onChanged,
    this.focusNode,
    this.nextFocus,
    this.advanceWhenFull = false,
    this.readOnly = false,
    this.hasError = false,
  });

  final TextEditingController controller;
  final String unit;
  final String semanticLabel;
  final int maxDigits;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final FocusNode? nextFocus;

  /// Passa alla casella dopo quando le cifre sono complete.
  final bool advanceWhenFull;
  final bool readOnly;
  final bool hasError;

  @override
  State<_UnitBox> createState() => _UnitBoxState();
}

class _UnitBoxState extends State<_UnitBox> {
  int _length = 0;

  void _onChanged(String text) {
    final grew = text.length > _length;
    _length = text.length;
    widget.onChanged(text);
    if (widget.advanceWhenFull && grew && text.length == widget.maxDigits) {
      _goNext();
    }
  }

  void _goNext() {
    final next = widget.nextFocus;
    next == null ? FocusScope.of(context).unfocus() : next.requestFocus();
  }

  /// Toccando una casella piena si riscrive il numero, senza cancellarlo.
  void _selectAll() => widget.controller.selection =
      TextSelection(baseOffset: 0, extentOffset: widget.controller.text.length);

  @override
  Widget build(BuildContext context) {
    final muted = widget.readOnly;
    final errorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppTheme.accentRed, width: 1.5),
    );
    return Row(
      children: [
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              label: widget.semanticLabel,
              child: Focus(
                skipTraversal: true,
                canRequestFocus: false,
                onFocusChange: (focused) {
                  _length = widget.controller.text.length;
                  if (focused && !widget.readOnly) _selectAll();
                },
                child: TextField(
                  controller: widget.controller,
                  focusNode: widget.focusNode,
                  readOnly: widget.readOnly,
                  keyboardType: TextInputType.number,
                  textInputAction: widget.nextFocus == null
                      ? TextInputAction.done
                      : TextInputAction.next,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(widget.maxDigits),
                  ],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color:
                          muted ? AppTheme.textSecondary : AppTheme.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800),
                  decoration: InputDecoration(
                    hintText: '0',
                    hintStyle: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 22,
                        fontWeight: FontWeight.w800),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
                    enabledBorder: widget.hasError ? errorBorder : null,
                    focusedBorder: widget.hasError ? errorBorder : null,
                  ),
                  onChanged: _onChanged,
                  onEditingComplete: _goNext,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        // Già detta dall'etichetta della casella.
        ExcludeSemantics(
          child: Text(widget.unit,
              style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
