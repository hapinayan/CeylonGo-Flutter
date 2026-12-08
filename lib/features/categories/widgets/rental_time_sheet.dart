import 'package:flutter/material.dart';

Future<TimeOfDay?> showRentalTimeSheet(
  BuildContext context, {
  required String title,
  required TimeOfDay initialTime,
}) => showModalBottomSheet<TimeOfDay>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => RentalTimeSheet(title: title, initialTime: initialTime),
);

class RentalTimeSheet extends StatefulWidget {
  final String title;
  final TimeOfDay initialTime;

  const RentalTimeSheet({
    super.key,
    required this.title,
    required this.initialTime,
  });

  @override
  State<RentalTimeSheet> createState() => _RentalTimeSheetState();
}

class _RentalTimeSheetState extends State<RentalTimeSheet> {
  late int _hour = _displayHour(widget.initialTime.hour);
  late int _minute = widget.initialTime.minute;
  late bool _pm = widget.initialTime.hour >= 12;

  int _displayHour(int hour) => hour % 12 == 0 ? 12 : hour % 12;
  String _two(int value) => value.toString().padLeft(2, '0');
  TimeOfDay get _time =>
      TimeOfDay(hour: _hour % 12 + (_pm ? 12 : 0), minute: _minute);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleLarge),
            const Text('Asia/Colombo'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Hour'),
                    child: DropdownButton<int>(
                      key: const Key('rental_time_hour'),
                      isExpanded: true,
                      value: _hour,
                      items: [
                        for (var hour = 1; hour <= 12; hour++)
                          DropdownMenuItem(
                            value: hour,
                            child: Text(_two(hour)),
                          ),
                      ],
                      onChanged: (value) => setState(() => _hour = value!),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Minute'),
                    child: DropdownButton<int>(
                      key: const Key('rental_time_minute'),
                      isExpanded: true,
                      value: _minute,
                      items: [
                        for (var minute = 0; minute < 60; minute++)
                          DropdownMenuItem(
                            value: minute,
                            child: Text(_two(minute)),
                          ),
                      ],
                      onChanged: (value) => setState(() => _minute = value!),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('AM')),
                ButtonSegment(value: true, label: Text('PM')),
              ],
              selected: {_pm},
              onSelectionChanged: (selection) =>
                  setState(() => _pm = selection.single),
            ),
            const SizedBox(height: 12),
            Text(
              'Selected time: ${_two(_hour)}:${_two(_minute)} ${_pm ? 'PM' : 'AM'}',
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _time),
                  child: const Text('Confirm Time'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
