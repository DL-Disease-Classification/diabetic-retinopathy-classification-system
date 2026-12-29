import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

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

/// Specialty: pick from the list, or "Other" to type it.
class SpecialtyPicker extends StatelessWidget {
  final TextEditingController controller;
  final String? label;
  const SpecialtyPicker({super.key, required this.controller, this.label});

  @override
  Widget build(BuildContext context) => ChoicePicker(
        controller: controller,
        label: label,
        choices: specialtyChoices,
        icon: Icons.local_hospital_outlined,
        hintKey: 'choose_specialty',
        otherKey: 'other_specialty',
        typeKey: 'type_specialty',
      );
}

/// Hospital or clinic: pick from the list, or "Other" to type it.
class WorkplaceField extends StatelessWidget {
  final TextEditingController controller;
  final String? label;
  const WorkplaceField({super.key, required this.controller, this.label});

  @override
  Widget build(BuildContext context) => ChoicePicker(
        controller: controller,
        label: label,
        choices: workplaceChoices,
        icon: Icons.apartment_outlined,
        hintKey: 'choose_workplace',
        otherKey: 'other_workplace',
        typeKey: 'type_workplace',
      );
}

/// A dropdown whose last choice, "Other", opens a text field. Typing isn't
/// possible any other way. Reads and writes [controller], so the screens
/// using it only look at the text.
class ChoicePicker extends StatefulWidget {
  final TextEditingController controller;
  final String? label;
  final List<(String, String)> choices;
  final IconData icon;
  final String hintKey;
  final String otherKey;
  final String typeKey;
  const ChoicePicker({
    super.key,
    required this.controller,
    required this.label,
    required this.choices,
    required this.icon,
    required this.hintKey,
    required this.otherKey,
    required this.typeKey,
  });

  @override
  State<ChoicePicker> createState() => _ChoicePickerState();
}

class _ChoicePickerState extends State<ChoicePicker> {
  static const _other = '__other__';
  String? selected; // a listed choice (Arabic text as the id), _other, or null

  @override
  void initState() {
    super.initState();
    final current = widget.controller.text.trim();
    if (current.isEmpty) return;
    // An existing value, in either language, selects its choice
    final match = widget.choices.where((c) => c.$1 == current || c.$2 == current);
    selected = match.isEmpty ? _other : match.first.$1;
  }

  void _select(String? v, bool ar) {
    if (v == null || v == selected) return;
    setState(() {
      selected = v;
      if (v == _other) {
        widget.controller.clear(); // it held a listed choice
      } else {
        widget.controller.text = _pick(widget.choices.firstWhere((c) => c.$1 == v), ar);
      }
    });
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
          menuMaxHeight: 380,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: s.t(widget.hintKey),
            prefixIcon: Icon(widget.icon),
          ),
          items: [
            for (final c in widget.choices)
              DropdownMenuItem(
                  value: c.$1, child: Text(_pick(c, ar), overflow: TextOverflow.ellipsis)),
            DropdownMenuItem(value: _other, child: Text(s.t(widget.otherKey))),
          ],
          onChanged: (v) => _select(v, ar),
        ),
        // "Other": type it
        if (selected == _other) ...[
          const SizedBox(height: 10),
          TextField(
            controller: widget.controller,
            autofocus: widget.controller.text.isEmpty,
            decoration: InputDecoration(hintText: s.t(widget.typeKey)),
          ),
        ],
      ],
    );
  }
}
