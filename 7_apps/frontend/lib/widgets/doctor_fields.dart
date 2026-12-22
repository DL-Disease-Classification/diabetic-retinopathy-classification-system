import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// Ready-made choices for a doctor's specialty and workplace, so doctors pick
/// instead of typing (fewer spelling differences, cleaner data).
/// Edit these lists to add or remove choices. Each entry: (Arabic, English).

const specialtyChoices = <(String, String)>[
  ('طب وجراحة العيون', 'Ophthalmology'),
  ('أمراض الشبكية', 'Retina specialist'),
  ('الغدد الصماء والسكري', 'Endocrinology and diabetes'),
  ('الطب الباطني', 'Internal medicine'),
  ('طب الأسرة', 'Family medicine'),
  ('الطب العام', 'General practice'),
  ('البصريات', 'Optometry'),
];

const workplaceChoices = <(String, String)>[
  ('مستشفى سانت جون للعيون – القدس', 'St John Eye Hospital – Jerusalem'),
  ('مستشفى المقاصد – القدس', 'Makassed Hospital – Jerusalem'),
  ('مستشفى المطلع – القدس', 'Augusta Victoria Hospital – Jerusalem'),
  ('مستشفى النجاح الوطني الجامعي – نابلس', 'An-Najah National University Hospital – Nablus'),
  ('مستشفى رفيديا الحكومي – نابلس', 'Rafidia Government Hospital – Nablus'),
  ('مستشفى ثابت ثابت الحكومي – طولكرم', 'Thabet Thabet Government Hospital – Tulkarm'),
  ('مجمع فلسطين الطبي – رام الله', 'Palestine Medical Complex – Ramallah'),
  ('مستشفى الخليل الحكومي – الخليل', 'Hebron Government Hospital – Hebron'),
  ('مستشفى جنين الحكومي – جنين', 'Jenin Government Hospital – Jenin'),
  ('مستشفى بيت جالا الحكومي – بيت جالا', 'Beit Jala Government Hospital – Beit Jala'),
  ('مستشفى درويش نزال – قلقيلية', 'Darwish Nazzal Hospital – Qalqilya'),
  ('عيادات وكالة الغوث (الأونروا)', 'UNRWA clinic'),
  ('مركز صحي حكومي', 'Government health center'),
  ('عيادة خاصة', 'Private clinic'),
];

String _pick((String, String) c, bool ar) => ar ? c.$1 : c.$2;

/// Specialty as a dropdown, with "Other" to type one that isn't listed.
/// Reads and writes [controller], so the screens using it don't change.
class SpecialtyPicker extends StatefulWidget {
  final TextEditingController controller;
  final String? label;
  const SpecialtyPicker({super.key, required this.controller, this.label});

  @override
  State<SpecialtyPicker> createState() => _SpecialtyPickerState();
}

class _SpecialtyPickerState extends State<SpecialtyPicker> {
  static const _other = '__other__';
  String? selected; // a listed choice (Arabic text as the id), _other, or null

  @override
  void initState() {
    super.initState();
    final current = widget.controller.text.trim();
    if (current.isEmpty) return;
    // An existing value, in either language, selects its choice
    final match = specialtyChoices.where((c) => c.$1 == current || c.$2 == current);
    selected = match.isEmpty ? _other : match.first.$1;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final ar = s.isArabic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: selected,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: s.t('choose_specialty'),
            prefixIcon: const Icon(Icons.local_hospital_outlined),
          ),
          items: [
            for (final c in specialtyChoices)
              DropdownMenuItem(value: c.$1, child: Text(_pick(c, ar))),
            DropdownMenuItem(value: _other, child: Text(s.t('other_specialty'))),
          ],
          onChanged: (v) => setState(() {
            selected = v;
            if (v == _other) {
              // Keep what was typed before, unless it was a listed choice
              final t = widget.controller.text.trim();
              if (specialtyChoices.any((c) => c.$1 == t || c.$2 == t)) {
                widget.controller.clear();
              }
            } else if (v != null) {
              final c = specialtyChoices.firstWhere((c) => c.$1 == v);
              widget.controller.text = _pick(c, ar);
            }
          }),
        ),
        // "Other": type it
        if (selected == _other) ...[
          const SizedBox(height: 10),
          TextField(
            controller: widget.controller,
            autofocus: widget.controller.text.isEmpty,
            decoration: InputDecoration(hintText: s.t('type_specialty')),
          ),
        ],
      ],
    );
  }
}

/// Workplace: type freely, with matching hospitals suggested as you type
/// (all of them when the field is empty).
class WorkplaceField extends StatefulWidget {
  final TextEditingController controller;
  final String? label;
  const WorkplaceField({super.key, required this.controller, this.label});

  @override
  State<WorkplaceField> createState() => _WorkplaceFieldState();
}

class _WorkplaceFieldState extends State<WorkplaceField> {
  final focus = FocusNode();

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final ar = s.isArabic;
    final all = [for (final c in workplaceChoices) _pick(c, ar)];

    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: focus,
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        if (q.isEmpty) return all;
        return all.where((o) => o.toLowerCase().contains(q));
      },
      fieldViewBuilder: (context, ctrl, node, onSubmit) => TextField(
        controller: ctrl,
        focusNode: node,
        onSubmitted: (_) => onSubmit(),
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: s.t('choose_workplace'),
          prefixIcon: const Icon(Icons.apartment_outlined),
        ),
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: AlignmentDirectional.topStart,
        child: Material(
          elevation: 6,
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260, maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              shrinkWrap: true,
              children: [
                for (final o in options)
                  InkWell(
                    onTap: () => onSelected(o),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Text(o, style: const TextStyle(fontSize: AppText.body)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
