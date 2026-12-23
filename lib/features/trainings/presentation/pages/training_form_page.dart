import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/util/date_formatters.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/confirm_doubts.dart';
import '../../domain/entities/training.dart';
import '../../domain/training_validation.dart';
import '../controllers/trainings_controller.dart';
import '../training_format.dart';
import '../widgets/pace_slider.dart';
import '../widgets/training_choice_chip.dart';
import '../widgets/training_list_tile.dart'
    show trainingTypeColor, trainingTypeIcon;
import '../widgets/unit_fields.dart';

/// Crea o modifica un allenamento. Legge [TrainingsController] dal Provider.
/// Torna `true` al chiamante se ha salvato o eliminato.
class TrainingFormPage extends StatefulWidget {
  const TrainingFormPage({super.key, this.initial});

  final Training? initial;

  @override
  State<TrainingFormPage> createState() => _TrainingFormPageState();
}

class _TrainingFormPageState extends State<TrainingFormPage> {
  /// Oltre questa distanza gli slider per chilometro sarebbero troppi.
  static const _maxKmForSplits = 60;

  static const _trackerOpenKey = 'training_tracker_open';

  final _formKey = GlobalKey<FormState>();
  final _trackerKey = GlobalKey();
  final _distanceKey = GlobalKey();
  final _timeKey = GlobalKey();
  final _durationKey = GlobalKey();
  late final String _id;
  late DateTime _date;
  late TrainingType _type;
  late Set<TechnicalCategory> _categories;
  double? _km;

  /// Tempo di corsa o camminata, in secondi.
  int? _seconds;
  late final TextEditingController _duration;
  late final TextEditingController _notes;

  /// Passo medio scelto con lo slider: finché vale, il tempo ne deriva.
  /// Null quando comanda il tempo scritto a mano.
  int? _chosenPace;

  /// Passi per tratto. Può essere più lunga della distanza: accorciarla e
  /// riallungarla mentre si scrive non deve far perdere le correzioni.
  final List<int> _kmPaces = [];
  bool _byKm = false;

  int? _effort;
  RunSurface? _surface;
  RunKind? _kind;
  late final TextEditingController _avgHeartRate;
  late final TextEditingController _maxHeartRate;
  late final TextEditingController _elevation;
  late final TextEditingController _calories;
  late final TextEditingController _cadence;
  late final TextEditingController _steps;
  bool _trackerOpen = false;
  bool _saving = false;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final t = widget.initial;
    final now = DateTime.now();
    _id = t?.id ?? const Uuid().v4();
    _date = t?.date ?? DateTime(now.year, now.month, now.day);
    _type = t?.type ?? TrainingType.running;
    _categories = {...?t?.categories};
    _km = t?.distanceKm;
    _seconds = t?.runSeconds;
    _duration =
        TextEditingController(text: t?.durationMinutes?.toString() ?? '');
    _notes = TextEditingController(text: t?.notes ?? '');
    final d = t?.details ?? const RunDetails();
    _kmPaces.addAll(d.kmPaces);
    _byKm = d.kmPaces.isNotEmpty;
    _effort = d.effort;
    _surface = d.surface;
    _kind = d.kind;
    TextEditingController number(int? value) =>
        TextEditingController(text: value?.toString() ?? '');
    _avgHeartRate = number(d.avgHeartRate);
    _maxHeartRate = number(d.maxHeartRate);
    _elevation = number(d.elevationMeters);
    _calories = number(d.calories);
    _cadence = number(d.cadence);
    _steps = number(d.steps);
    _trackerOpen = d.hasTrackerData;
    if (!_isEdit) _restoreTrackerOpen();
  }

  @override
  void dispose() {
    _duration.dispose();
    _notes.dispose();
    _avgHeartRate.dispose();
    _maxHeartRate.dispose();
    _elevation.dispose();
    _calories.dispose();
    _cadence.dispose();
    _steps.dispose();
    super.dispose();
  }

  /// Chi l'ultima volta ha usato i dati del tracker li ritrova già aperti. È
  /// una comodità: se le preferenze non si leggono la sezione resta chiusa.
  Future<void> _restoreTrackerOpen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final open = prefs.getBool(_trackerOpenKey) ?? false;
      if (open && mounted) setState(() => _trackerOpen = true);
    } catch (_) {}
  }

  Future<void> _rememberTrackerOpen(bool open) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_trackerOpenKey, open);
    } catch (_) {}
  }

  // ── Distanza, tempo e passo ───────────────────────────────────

  bool get _canSplit => _km != null && _km! <= _maxKmForSplits;
  bool get _usesSplits => _byKm && _canSplit;

  /// Passi dei soli tratti della distanza attuale.
  List<int> get _activePaces =>
      _kmPaces.take(stretchLengths(_km ?? 0).length).toList();

  /// Passo medio attuale, da qualunque parte arrivi.
  int? get _averagePace {
    final km = _km;
    if (!_usesSplits && _chosenPace != null) return _chosenPace;
    final seconds = _seconds;
    if (km == null || seconds == null) return null;
    return (seconds / km).round();
  }

  /// Riallinea tempo e tratti dopo un cambio di distanza, passo o tratti.
  void _syncTime() {
    final km = _km;
    if (km == null) return;
    if (_usesSplits) {
      // I chilometri nuovi partono dalla media di quelli già indicati: il
      // tempo scritto si riferisce ancora alla distanza di prima.
      final fill = _kmPaces.isEmpty
          ? defaultPaceOf(_type)
          : (_kmPaces.reduce((a, b) => a + b) / _kmPaces.length).round();
      while (_kmPaces.length < stretchLengths(km).length) {
        _kmPaces.add(fill);
      }
      _setTime(totalSecondsOf(_activePaces, km));
    } else if (_chosenPace != null) {
      _setTime((_chosenPace! * km).round());
    }
  }

  void _setTime(int seconds) => _seconds = seconds > 0 ? seconds : null;

  void _setAveragePace(int pace) => setState(() {
        _chosenPace = pace;
        _syncTime();
      });

  void _toggleByKm(bool on) => setState(() {
        if (on) {
          _kmPaces.clear(); // tutti ripartono dal passo medio
          final fill = _averagePace ?? defaultPaceOf(_type);
          _kmPaces.addAll([for (final _ in stretchLengths(_km ?? 0)) fill]);
        }
        _byKm = on;
        _chosenPace = null; // il tempo resta quello raggiunto
        if (on) _syncTime();
      });

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      _reveal(invalid);
      return;
    }
    final details = RunDetails(
      kmPaces: _type.hasDistance && _usesSplits ? _activePaces : const [],
      effort: _effort,
      surface: _surface,
      kind: _kind,
      avgHeartRate: int.tryParse(_avgHeartRate.text),
      maxHeartRate: int.tryParse(_maxHeartRate.text),
      elevationMeters: int.tryParse(_elevation.text),
      calories: int.tryParse(_calories.text),
      cadence: int.tryParse(_cadence.text),
      steps: int.tryParse(_steps.text),
    );
    final training = Training(
      id: _id,
      date: _date,
      type: _type,
      durationMinutes: int.tryParse(_duration.text.trim()),
      distanceKm: _km,
      runSeconds: _seconds,
      categories: _categories,
      notes: _notes.text,
      details: details,
    ).normalized();
    if (!await _confirm(training) || !mounted) return;
    setState(() => _saving = true);
    final message = await context.read<TrainingsController>().save(training);
    if (!mounted) return;
    setState(() => _saving = false);
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (_type.hasDistance) {
      _rememberTrackerOpen(training.details.hasTrackerData);
    }
    Navigator.of(context).maybePop(true);
  }

  /// Chiede conferma di ciò che sembra un errore di battitura; false se si
  /// vuole correggere, e allora porta al campo del primo dubbio.
  Future<bool> _confirm(Training t) async {
    final doubts = trainingDoubtsOf(t,
        old: widget.initial,
        others: context.read<TrainingsController>().trainings);
    if (await confirmDoubts(
        context, [for (final d in doubts) _describe(d, t)])) {
      return true;
    }
    if (!mounted) return false;
    if (doubts.first == TrainingDoubt.stepsMismatch) {
      setState(() => _trackerOpen = true);
      await WidgetsBinding.instance.endOfFrame;
    }
    final field = switch (doubts.first) {
      TrainingDoubt.tooFast || TrainingDoubt.tooSlow => _timeKey,
      TrainingDoubt.tooLong => _durationKey,
      TrainingDoubt.tooFar => _distanceKey,
      TrainingDoubt.stepsMismatch => _trackerKey,
      TrainingDoubt.duplicate => null,
    }
        ?.currentContext;
    if (field != null && field.mounted) {
      Scrollable.ensureVisible(field,
          alignment: 0.2, duration: const Duration(milliseconds: 250));
    }
    return false;
  }

  static String _describe(TrainingDoubt doubt, Training t) {
    final activity =
        t.type == TrainingType.walking ? 'una camminata' : 'una corsa';
    String km() => '${formatKm(t.distanceKm!, decimals: 3)} km';
    String pace() => 'Hai scritto ${km()} in '
        '${formatDurationWords(t.runSeconds!)}, cioè '
        '${formatPace(t.paceSecondsPerKm!)} al km';
    return switch (doubt) {
      TrainingDoubt.tooFast => '${pace()}: sembra troppo veloce per $activity.',
      TrainingDoubt.tooSlow => '${pace()}: sembra troppo lento per $activity.',
      TrainingDoubt.tooLong => 'Hai scritto una durata di '
          '${formatDurationWords(t.durationMinutes! * 60)}: sembra troppo per '
          'un allenamento.',
      TrainingDoubt.tooFar => 'Hai scritto ${km()}: è una distanza molto alta.',
      TrainingDoubt.stepsMismatch =>
        'Hai scritto ${t.details.steps} passi in ${km()}: i due numeri non '
            'vanno d\'accordo.',
      TrainingDoubt.duplicate => 'C\'è già un allenamento uguale il '
          '${formatDayMonthYear(t.date)}: stesso tipo e stessa '
          '${t.type.hasDistance ? 'distanza' : 'durata'}.',
    };
  }

  /// Porta in vista il primo campo da correggere: il modulo è più lungo dello
  /// schermo e l'errore potrebbe essere fuori, o nella sezione chiusa.
  void _reveal(Set<FormFieldState<Object?>> invalid) {
    bool inTracker(BuildContext field) {
      var found = false;
      field.visitAncestorElements((e) {
        found = e.widget.key == _trackerKey;
        return !found;
      });
      return found;
    }

    double top(FormFieldState<Object?> f) =>
        (f.context.findRenderObject()! as RenderBox)
            .localToGlobal(Offset.zero)
            .dy;

    final hidden = invalid.where((f) => inTracker(f.context)).toSet();
    final visible = invalid.difference(hidden);
    if (visible.isEmpty && !_trackerOpen) {
      setState(() => _trackerOpen = true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final fields = (visible.isEmpty ? hidden : visible).toList()
        ..sort((a, b) => top(a).compareTo(top(b)));
      Scrollable.ensureVisible(fields.first.context,
          alignment: 0.2, duration: const Duration(milliseconds: 250));
    });
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminare questo allenamento?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Elimina', style: TextStyle(color: AppTheme.accentRed)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await context.read<TrainingsController>().remove(_id);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).maybePop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Impossibile eliminare l\'allenamento')));
    }
  }

  String? _validateDuration(String? v) {
    final n = int.tryParse((v ?? '').trim());
    return (n == null || n <= 0) ? 'Durata non valida' : null;
  }

  /// Campo facoltativo: vuoto va bene, altrimenti dentro [range].
  static String? _validateOptional(String? v, ({int min, int max}) range) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return null;
    final n = int.tryParse(text);
    return n == null || n < range.min || n > range.max
        ? 'Tra ${range.min} e ${range.max}'
        : null;
  }

  String? _validateMaxHeartRate(String? v) {
    final error = _validateOptional(v, RunLimits.heartRate);
    if (error != null) return error;
    final max = int.tryParse(v ?? ''), avg = int.tryParse(_avgHeartRate.text);
    return max != null && avg != null && max < avg
        ? 'Più basso del medio'
        : null;
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: Text(_isEdit ? 'Modifica allenamento' : 'Nuovo allenamento'),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: 'Elimina',
              icon:
                  Icon(Icons.delete_outline_rounded, color: AppTheme.accentRed),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        // Non una ListView: smonterebbe i campi fuori schermo e il Form non
        // li controllerebbe più.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Chip che vanno a capo: con cinque tipi una barra a segmenti
              // non starebbe su uno schermo stretto.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in TrainingType.values)
                    TrainingChoiceChip(
                      icon: trainingTypeIcon(t),
                      label: t.label,
                      selected: _type == t,
                      color: trainingTypeColor(t),
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.event_rounded, color: AppTheme.accentGreen),
                title: Text(formatDayMonthYear(_date),
                    style: TextStyle(color: AppTheme.textPrimary)),
                subtitle: Text('Data',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                onTap: _pickDate,
              ),
              if (_type.hasDistance) ...[
                _sectionTitle(
                    _type == TrainingType.walking ? 'Camminata' : 'Corsa'),
                KeyedSubtree(
                  key: _distanceKey,
                  child: DistanceField(
                    key: const Key('distance_field'),
                    initialKm: _km,
                    onChanged: (km) => setState(() {
                      _km = km;
                      _syncTime();
                    }),
                  ),
                ),
                const SizedBox(height: 16),
                KeyedSubtree(
                  key: _timeKey,
                  child: DurationField(
                    key: const Key('run_time_field'),
                    title: _type == TrainingType.walking
                        ? 'Tempo'
                        : 'Tempo di corsa',
                    seconds: _seconds,
                    readOnly: _usesSplits,
                    onChanged: (seconds) => setState(() {
                      _seconds = seconds;
                      _chosenPace = null;
                    }),
                  ),
                ),
                if (_usesSplits || (_km != null && _seconds != null))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                        [
                          if (_km != null && _seconds != null)
                            '${formatKm(_km!, decimals: 3)} km in '
                                '${formatDurationWords(_seconds!)}',
                          if (_usesSplits) 'somma dei singoli chilometri',
                        ].join(' · '),
                        style: TextStyle(
                            color: AppTheme.textSecondary, fontSize: 13)),
                  ),
                const SizedBox(height: 16),
                ..._paceFields(),
              ],
              if (_type.hasDuration) ...[
                _sectionTitle(
                    _type.hasTechnical ? 'Parte tecnica' : _type.label),
                KeyedSubtree(
                  key: _durationKey,
                  child: TextFormField(
                    key: const Key('duration_field'),
                    controller: _duration,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Durata (minuti)'),
                    validator: _validateDuration,
                  ),
                ),
              ],
              if (_type.hasTechnical) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in TechnicalCategory.values)
                      TrainingChoiceChip(
                        label: c.label,
                        selected: _categories.contains(c),
                        color: AppTheme.accentGreen,
                        onSelected: (on) => setState(() =>
                            on ? _categories.add(c) : _categories.remove(c)),
                      ),
                  ],
                ),
              ],
              if (_type.hasDistance) ..._detailFields(),
              _sectionTitle('Note'),
              TextFormField(
                controller: _notes,
                maxLines: 3,
                minLines: 2,
                decoration: const InputDecoration(hintText: 'Facoltative'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('save_button'),
                onPressed: _saving ? null : _save,
                child: const Text('Salva'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _paceFields() {
    final color = trainingTypeColor(_type);
    final range = paceRangeOf(_type);
    final average = _averagePace;
    final km = _km;
    return [
      if (_usesSplits)
        SliderHeader(
          label: 'Passo medio',
          value: average == null ? '—' : '${formatPace(average.toDouble())}/km',
          color: color,
        )
      else
        PaceSlider(
          key: const Key('average_pace'),
          label: 'Passo medio',
          pace: average,
          fallback: defaultPaceOf(_type),
          range: range,
          color: color,
          onChanged: _setAveragePace,
        ),
      SwitchListTile(
        key: const Key('by_km_switch'),
        contentPadding: EdgeInsets.zero,
        title: Text('Chilometro per chilometro',
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 14)),
        subtitle: Text(
            km == null
                ? 'Scrivi prima la distanza'
                : _canSplit
                    ? 'Un passo diverso per ogni km'
                    : 'Disponibile fino a $_maxKmForSplits km',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
        activeThumbColor: AppTheme.accentGreen,
        value: _usesSplits,
        onChanged: _canSplit ? _toggleByKm : null,
      ),
      if (_usesSplits)
        for (final (i, length) in stretchLengths(km!).indexed)
          PaceSlider(
            key: Key('km_pace_$i'),
            label: length == 1
                ? 'Km ${i + 1}'
                : '${i == 0 ? '' : 'Ultimi '}${(length * 1000).round()} m',
            pace: _kmPaces[i],
            fallback: defaultPaceOf(_type),
            range: range,
            color: color,
            onChanged: (pace) => setState(() {
              _kmPaces[i] = pace;
              _syncTime();
            }),
          ),
    ];
  }

  List<Widget> _detailFields() {
    final color = trainingTypeColor(_type);
    final isWalk = _type == TrainingType.walking;
    return [
      _sectionTitle('Com\'è andata'),
      EffortSlider(
        effort: _effort,
        color: color,
        onChanged: (v) => setState(() => _effort = v),
      ),
      const SizedBox(height: 4),
      _choices('Percorso', RunSurface.values, _surface, (s) => s.label,
          (s) => setState(() => _surface = s)),
      if (!isWalk) ...[
        const SizedBox(height: 12),
        _choices('Tipo di corsa', RunKind.values, _kind, (k) => k.label,
            (k) => setState(() => _kind = k)),
      ],
      const SizedBox(height: 12),
      ListTile(
        key: const Key('tracker_header'),
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.watch_rounded, color: color),
        title: Text('Dati del tracker',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.w700)),
        subtitle: Text(
            'Battito, dislivello, calorie, ${isWalk ? 'passi' : 'cadenza'}',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
        trailing: Icon(
            _trackerOpen
                ? Icons.expand_less_rounded
                : Icons.expand_more_rounded,
            color: AppTheme.textSecondary),
        onTap: () => setState(() => _trackerOpen = !_trackerOpen),
      ),
      Visibility(
        key: _trackerKey,
        visible: _trackerOpen,
        maintainState: true, // anche chiusi, i campi vanno controllati
        child: Column(
          children: [
            const SizedBox(height: 8),
            _numberPair(
              _number('avg_hr_field', _avgHeartRate, 'Battito medio', 'bpm',
                  RunLimits.heartRate),
              _number('max_hr_field', _maxHeartRate, 'Battito max', 'bpm',
                  RunLimits.heartRate,
                  validator: _validateMaxHeartRate),
            ),
            const SizedBox(height: 12),
            _numberPair(
              _number('elevation_field', _elevation, 'Dislivello', 'm',
                  RunLimits.elevation),
              _number('calories_field', _calories, 'Calorie', 'kcal',
                  RunLimits.calories),
            ),
            const SizedBox(height: 12),
            if (isWalk)
              _number('steps_field', _steps, 'Passi totali', 'passi',
                  RunLimits.steps)
            else
              _number('cadence_field', _cadence, 'Cadenza', 'passi/min',
                  RunLimits.cadence),
          ],
        ),
      ),
    ];
  }

  Widget _choices<T>(String title, List<T> values, T? selected,
          String Function(T) label, ValueChanged<T?> onChanged) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in values)
                TrainingChoiceChip(
                  label: label(v),
                  selected: v == selected,
                  color: trainingTypeColor(_type),
                  // Un secondo tocco toglie la scelta: è facoltativa.
                  onSelected: (on) => onChanged(on ? v : null),
                ),
            ],
          ),
        ],
      );

  Widget _numberPair(Widget a, Widget b) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: a),
          const SizedBox(width: 12),
          Expanded(child: b),
        ],
      );

  Widget _number(String key, TextEditingController controller, String label,
          String unit, ({int min, int max}) range,
          {FormFieldValidator<String>? validator}) =>
      TextFormField(
        key: Key(key),
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label, suffixText: unit),
        validator: validator ?? (v) => _validateOptional(v, range),
      );
}
