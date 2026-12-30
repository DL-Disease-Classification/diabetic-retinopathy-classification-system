import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/medicine.dart';
import '../screens/medicines_screen.dart';
import '../services/health_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'doctor_fields.dart' show ChoicePicker;
import 'dose_week.dart';
import 'health_widgets.dart' show parseNumber;

TimeOfDay _time(String t) {
  final p = t.split(':');
  return TimeOfDay(hour: int.tryParse(p.first) ?? 0, minute: int.tryParse(p.last) ?? 0);
}

String _key(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "8:00 AM" the way the phone writes times.
String medicineTime(BuildContext context, String t) =>
    MaterialLocalizations.of(context).formatTimeOfDay(_time(t));

/// "Every day · 8:00 AM, 8:00 PM"
String medicineSchedule(BuildContext context, Medicine m) {
  final s = S.of(context);
  final day = m.weekday == null
      ? s.t('med_daily')
      : s.t('med_every').replaceAll('{day}', s.t('weekday_${m.weekday}'));
  final times = m.times.map((t) => medicineTime(context, t)).join(s.isArabic ? '، ' : ', ');
  return '$day · $times';
}

/// 500.0 -> "500", 2.5 -> "2.5"
String _plain(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');

/// "500 mg", kept left to right inside Arabic text.
String _mg(double v) => '\u2066${_plain(v)} mg\u2069';

/// "Metformin · 500 mg".
String medicineLabel(Medicine m) =>
    m.strength == null ? m.name : '${m.name} · ${_mg(m.strength!)}';

/// "حبتان", "نصف حبة", "10 وحدات"... or '' when it isn't known.
String medicineAmount(S s, Medicine m) {
  final v = m.amount;
  if (v == null || m.form == MedicineForm.other) return '';
  if (m.form == MedicineForm.insulin) return s.t('med_units').replaceAll('{n}', _plain(v));
  final fixed = switch (v) {
    0.5 => 'med_tab_half',
    1.0 => 'med_tab_1',
    1.5 => 'med_tab_1h',
    2.0 => 'med_tab_2',
    _ => v == v.roundToDouble() && v <= 10 ? 'med_tab_few' : 'med_tab_n',
  };
  return s.t(fixed).replaceAll('{n}', _plain(v));
}

/// "Total per day: 1000 mg", or null when a number is missing.
String? medicineTotal(S s, Medicine m) {
  final v = m.dayTotal;
  if (v == null) return null;
  final amount =
      m.form == MedicineForm.insulin ? s.t('med_units').replaceAll('{n}', _plain(v)) : _mg(v);
  return s.t(m.weekday == null ? 'med_total' : 'med_total_week').replaceAll('{v}', amount);
}

/// Patient's home: today's doses, to tick off one by one.
class TodayMedicinesCard extends StatefulWidget {
  final String patientId;
  const TodayMedicinesCard({super.key, required this.patientId});

  @override
  State<TodayMedicinesCard> createState() => _TodayMedicinesCardState();
}

class _TodayMedicinesCardState extends State<TodayMedicinesCard> {
  late final stream = HealthService.watchMedicines(widget.patientId);
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    // "Time to take it" and a new day show up while the page stays open
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  void _tick(Medicine m, String time, bool taken) {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    HealthService.setTaken(widget.patientId, m, time, taken).then((_) {}, onError: (Object _) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('h_failed'))));
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    void openAll() => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MedicinesScreen(patientId: widget.patientId)));

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: AppTheme.card(),
      child: StreamBuilder<List<Medicine>>(
        stream: stream,
        builder: (context, snap) {
          final all = snap.data ?? const <Medicine>[];
          final today = [
            for (final m in all)
              if (m.dueToday && m.times.isNotEmpty) m,
          ]..sort((a, b) => a.times.first.compareTo(b.times.first));
          final count = today.fold<int>(0, (n, m) => n + m.times.length);
          final done =
              today.fold<int>(0, (n, m) => n + m.times.where(m.takenToday.contains).length);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SectionIcon(Icons.medication_outlined, SectionStyle.medicine),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s.t('med_today'),
                        style: const TextStyle(
                            fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                  ),
                  if (count > 0)
                    Text('$done / $count',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: done == count ? AppColors.success : AppColors.muted)),
                  TextButton(
                    onPressed: openAll,
                    child: Text(s.t(all.isEmpty ? 'med_add_short' : 'see_all')),
                  ),
                ],
              ),
              if (snap.hasError)
                Text(s.t('auth_err_generic'), style: const TextStyle(color: AppColors.danger))
              else if (!snap.hasData)
                const SizedBox(height: 40)
              else if (count == 0)
                Text(s.t(all.isEmpty ? 'med_none_home' : 'med_none_today'),
                    style: const TextStyle(color: AppColors.muted))
              else ...[
                for (final (i, m) in today.indexed) ...[
                  if (i > 0) const Divider(height: 20, color: AppColors.border),
                  _TodayMedicine(
                    key: ValueKey(m.id),
                    medicine: m,
                    onTick: (time, v) => _tick(m, time, v),
                  ),
                ],
                if (done == count)
                  Text(s.t('med_all_done'),
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, color: AppColors.success)),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// One medicine for today: its name once, then a box to tick for each time.
class _TodayMedicine extends StatelessWidget {
  final Medicine medicine;
  final void Function(String time, bool taken) onTick;
  const _TodayMedicine({super.key, required this.medicine, required this.onTick});

  /// A dose counts as "due now" for an hour, then as missed.
  static const _dueMinutes = 60;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final m = medicine;
    final now = TimeOfDay.now();
    final sub = [
      if (medicineAmount(s, m).isNotEmpty) '${medicineAmount(s, m)} ${s.t('med_each_time')}',
      if (m.dose.isNotEmpty) m.dose,
    ].join(' · ');

    Widget dose(String time) {
      final taken = m.takenToday.contains(time);
      final t = _time(time);
      final passed = (now.hour * 60 + now.minute) - (t.hour * 60 + t.minute);
      final status = taken
          ? 'med_taken'
          : passed < 0
              ? null
              : passed < _dueMinutes
                  ? 'med_due'
                  : 'med_late';
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Material(
          color: const Color(0xFFF1F6F8),
          borderRadius: BorderRadius.circular(13),
          clipBehavior: Clip.antiAlias,
          child: CheckboxListTile(
        value: taken,
        onChanged: (v) => onTick(time, v ?? false),
        contentPadding: const EdgeInsetsDirectional.only(start: 4, end: 14),
        visualDensity: const VisualDensity(vertical: -3),
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: AppColors.success,
        title: Row(
          children: [
            Expanded(
              child: Text(medicineTime(context, time),
                  style: TextStyle(
                      fontSize: AppText.body,
                      fontWeight: FontWeight.w600,
                      color: taken ? AppColors.muted : AppColors.ink)),
            ),
            if (status != null)
              Text(s.t(status),
                  style: TextStyle(
                      fontSize: AppText.small,
                      fontWeight: FontWeight.w700,
                      color: switch (status) {
                        'med_taken' => AppColors.success,
                        'med_due' => AppColors.primaryDark,
                        _ => const Color(0xFF8A5300),
                      })),
          ],
        ),
          ),
        ),
      );
    }

    // Its own Material, so the tap effect shows over the card's color
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(m.strength == null ? m.name : '${m.name} · ${_mg(m.strength!)}',
              style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
          if (sub.isNotEmpty)
            Text(sub, style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          for (final time in m.times) dose(time),
        ],
      ),
    );
  }
}

/// The whole list of medicines: read-only on the doctor's patient page, with a
/// button to change it on the patient's own "My health" tab.
class PatientMedicinesCard extends StatefulWidget {
  final String patientId;

  /// The patient looking at their own list: they can change it.
  final bool mine;
  const PatientMedicinesCard({super.key, required this.patientId, this.mine = false});

  @override
  State<PatientMedicinesCard> createState() => _PatientMedicinesCardState();
}

class _PatientMedicinesCardState extends State<PatientMedicinesCard> {
  late final stream = HealthService.watchMedicines(widget.patientId);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SectionIcon(Icons.medication_outlined, SectionStyle.medicine),
              const SizedBox(width: 10),
              Expanded(
                child: Text(s.t('med_title'),
                    style: const TextStyle(
                        fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
              ),
              if (widget.mine)
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => MedicinesScreen(patientId: widget.patientId))),
                  child: Text(s.t('med_manage')),
                ),
            ],
          ),
          if (!widget.mine) ...[
            const SizedBox(height: 4),
            Text(s.t('med_by_patient'),
                style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          ],
          StreamBuilder<List<Medicine>>(
            stream: stream,
            builder: (context, snap) {
              if (snap.hasError) {
                return Text(s.t('auth_err_generic'),
                    style: const TextStyle(color: AppColors.danger));
              }
              if (!snap.hasData) return const SkeletonList(count: 1);
              final list = snap.data!;
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(s.t('med_none'), style: const TextStyle(color: AppColors.muted)),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final m in list)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: MedicineText(medicine: m),
                    ),
                  DoseWeek(patientId: widget.patientId, medicines: list, mine: widget.mine),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Name, dose and schedule of one medicine.
class MedicineText extends StatelessWidget {
  final Medicine medicine;
  const MedicineText({super.key, required this.medicine});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final m = medicine;
    final amount = medicineAmount(s, m);
    final total = medicineTotal(s, m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(m.strength == null ? m.name : '${m.name} · ${_mg(m.strength!)}',
            style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
        if (amount.isNotEmpty)
          Text('$amount ${s.t('med_each_time')}',
              style: const TextStyle(fontSize: AppText.body)),
        Text(medicineSchedule(context, m),
            style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
        if (total != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
                color: AppColors.primarySoft, borderRadius: BorderRadius.circular(12)),
            child: Text(total,
                style: const TextStyle(
                    fontSize: AppText.body,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark)),
          ),
        if (m.dose.isNotEmpty) Text(m.dose, style: const TextStyle(fontSize: AppText.body)),
      ],
    );
  }
}

/// Add or change a medicine. Returns it, or null if the patient backed out.
Future<Medicine?> showMedicineSheet(BuildContext context, [Medicine? old]) =>
    showModalBottomSheet<Medicine>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _MedicineSheet(old: old),
    );

class _MedicineSheet extends StatefulWidget {
  final Medicine? old;
  const _MedicineSheet({this.old});

  @override
  State<_MedicineSheet> createState() => _MedicineSheetState();
}

class _MedicineSheetState extends State<_MedicineSheet> {
  /// Suggested times for each number of doses a day, spread over waking
  /// hours. The longest one is also the most the form allows.
  static const _presets = [
    ['08:00'],
    ['08:00', '20:00'],
    ['08:00', '14:00', '20:00'],
    ['08:00', '12:00', '16:00', '20:00'],
    ['08:00', '11:00', '14:00', '17:00', '20:00'],
    ['07:00', '10:00', '13:00', '16:00', '19:00', '22:00'],
  ];

  late final nameCtrl = TextEditingController(text: widget.old?.name ?? '');
  late final doseCtrl = TextEditingController(text: widget.old?.dose ?? '');
  late List<String> times = [...?widget.old?.times]; // one per dose
  late bool timesChanged = widget.old != null; // by the patient, so keep them
  late int? weekday = widget.old?.weekday;

  late MedicineForm form = widget.old?.form ?? MedicineForm.tablet;
  late bool formChanged = widget.old != null; // by the patient, so keep it
  late double tablets =
      widget.old?.form == MedicineForm.tablet ? (widget.old?.amount ?? 1) : 1;
  late final strengthCtrl = TextEditingController(
      text: widget.old?.strength == null ? '' : _plain(widget.old!.strength!));
  late final unitsCtrl = TextEditingController(
      text: widget.old?.form == MedicineForm.insulin && widget.old?.amount != null
          ? _plain(widget.old!.amount!)
          : '');
  String? errorKey;

  @override
  void initState() {
    super.initState();
    if (times.isEmpty) times = [..._presets.first];
    nameCtrl.addListener(_guessForm);
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    doseCtrl.dispose();
    strengthCtrl.dispose();
    unitsCtrl.dispose();
    super.dispose();
  }

  /// Insulin is counted in units, tablets in mg: picked from the name.
  void _guessForm() {
    final guess = MedicineForm.guess(nameCtrl.text);
    if (!formChanged && guess != form) setState(() => form = guess);
  }

  /// What the form says now. Null = a number that can't be right.
  Medicine? _draft() {
    final strengthText = form == MedicineForm.tablet ? strengthCtrl.text.trim() : '';
    final unitsText = form == MedicineForm.insulin ? unitsCtrl.text.trim() : '';
    // "1,000" is a thousand here, not 1.0
    final strength = parseNumber(
        strengthText.replaceFirst(RegExp(r'(?<=^[1-9١-٩])[,٬](?=.{3}$)'), ''));
    final units = parseNumber(unitsText);
    // Only to catch typos. These are not dose limits.
    if (strengthText.isNotEmpty && (strength == null || strength <= 0 || strength > 5000)) {
      return null;
    }
    if (unitsText.isNotEmpty && (units == null || units <= 0 || units > 300)) return null;
    return Medicine(
      id: widget.old?.id ?? '',
      name: nameCtrl.text.trim(),
      dose: doseCtrl.text.trim(),
      form: form,
      strength: strength,
      amount: switch (form) {
        MedicineForm.tablet => tablets,
        MedicineForm.insulin => units,
        MedicineForm.other => null,
      },
      times: [...times]..sort(),
      weekday: weekday,
    );
  }

  /// As many times as doses, never more or fewer.
  void _setCount(int n) => setState(() {
        final preset = _presets[n - 1];
        if (!timesChanged) {
          times = [...preset];
        } else if (n < times.length) {
          times = times.take(n).toList();
        } else {
          // Keep the patient's times, fill the rest with free suggested ones
          final free = [
            for (final t in {...preset, ..._presets.last}) if (!times.contains(t)) t,
          ];
          times = [...times, ...free.take(n - times.length)];
        }
        errorKey = null;
      });

  Future<void> _changeTime(int i) async {
    final t = await showTimePicker(context: context, initialTime: _time(times[i]));
    if (t == null || !mounted) return;
    setState(() {
      times = [...times]..[i] = _key(t);
      timesChanged = true;
      errorKey = null;
    });
  }

  void _save() {
    final m = _draft();
    final problem = nameCtrl.text.trim().isEmpty
        ? 'med_err_name'
        : m == null
            ? 'med_err_number'
            : (times.toSet().length < times.length ? 'med_err_same' : null);
    if (problem != null) {
      setState(() => errorKey = problem);
      return;
    }
    Navigator.of(context).pop(m);
  }

  Widget _numberField(TextEditingController c, String unit, String label, String help) =>
      TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textDirection: TextDirection.ltr,
        onChanged: (_) => setState(() => errorKey = null), // updates the total
        decoration: InputDecoration(
            labelText: label, helperText: help, helperMaxLines: 2, suffixText: unit),
      );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final draft = _draft();
    final total = draft == null ? null : medicineTotal(s, draft);
    Widget label(String key) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(s.t(key), style: const TextStyle(fontWeight: FontWeight.w600)),
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.t(widget.old == null ? 'med_add' : 'med_edit'),
                style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            ChoicePicker(
              controller: nameCtrl,
              label: s.t('med_name'),
              choices: medicineChoices,
              icon: Icons.medication_outlined,
              hintKey: 'med_choose',
              otherKey: 'med_other',
              typeKey: 'med_type',
            ),
            label('med_form'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in MedicineForm.values)
                  ChoiceChip(
                    label: Text(s.t('med_form_${f.name}')),
                    selected: form == f,
                    onSelected: (_) => setState(() {
                      form = f;
                      formChanged = true;
                      errorKey = null;
                    }),
                  ),
              ],
            ),
            if (form == MedicineForm.tablet) ...[
              const SizedBox(height: 14),
              _numberField(strengthCtrl, 'mg', s.t('med_strength'), s.t('med_strength_help')),
              label('med_tablets'),
              Row(
                children: [
                  IconButton.outlined(
                    tooltip: s.t('med_less'),
                    onPressed: tablets <= 0.5 ? null : () => setState(() => tablets -= 0.5),
                    icon: const Icon(Icons.remove),
                  ),
                  Expanded(
                    child: Text(
                      medicineAmount(
                          s,
                          Medicine(
                              id: '',
                              name: '',
                              dose: '',
                              times: const [],
                              form: MedicineForm.tablet,
                              amount: tablets)),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: AppText.subtitle, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: s.t('med_more'),
                    onPressed: tablets >= 10 ? null : () => setState(() => tablets += 0.5),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ] else if (form == MedicineForm.insulin) ...[
              const SizedBox(height: 14),
              _numberField(
                  unitsCtrl, s.t('med_unit'), s.t('med_units_each'), s.t('med_units_help')),
            ],
            label('med_when'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(s.t('med_daily')),
                  selected: weekday == null,
                  onSelected: (_) => setState(() => weekday = null),
                ),
                ChoiceChip(
                  label: Text(s.t('med_weekly')),
                  selected: weekday != null,
                  onSelected: (_) =>
                      setState(() => weekday = weekday ?? DateTime.now().weekday),
                ),
              ],
            ),
            if (weekday != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  // The week starts on Saturday here
                  for (final d in const [6, 7, 1, 2, 3, 4, 5])
                    ChoiceChip(
                      label: Text(s.t('weekday_$d')),
                      selected: weekday == d,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => weekday = d),
                    ),
                ],
              ),
            ],
            label(weekday == null ? 'med_count' : 'med_count_weekly'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var n = 1; n <= _presets.length; n++)
                  ChoiceChip(
                    label: Text('$n'),
                    selected: times.length == n,
                    showCheckmark: false,
                    onSelected: (_) => _setCount(n),
                  ),
              ],
            ),
            label('med_times'),
            for (final (i, t) in times.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton.icon(
                  onPressed: () => _changeTime(i),
                  icon: const Icon(Icons.schedule, size: 20),
                  label: Text(
                      '${s.t('med_slot').replaceAll('{n}', '${i + 1}')}: ${medicineTime(context, t)}'),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: doseCtrl,
              decoration: InputDecoration(
                  labelText: s.t('med_dose'), hintText: s.t('med_dose_hint')),
            ),
            if (total != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: AppColors.primarySoft, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(total,
                        style: const TextStyle(
                            fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(s.t('med_total_check'),
                        style:
                            const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(s.t('med_disclaimer'),
                style: const TextStyle(
                    fontSize: AppText.small, height: 1.4, color: AppColors.muted)),
            if (errorKey != null) ...[
              const SizedBox(height: 10),
              Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 18),
            ElevatedButton(onPressed: _save, child: Text(s.t('save'))),
          ],
        ),
      ),
    );
  }
}
