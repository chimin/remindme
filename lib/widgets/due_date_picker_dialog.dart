import 'package:flutter/material.dart';

class DueDatePickerDialog extends StatefulWidget {
  const DueDatePickerDialog({
    super.key,
    required this.initialDate,
    required this.today,
    required this.firstDate,
    required this.lastDate,
  });

  final DateTime initialDate;
  final DateTime today;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<DueDatePickerDialog> createState() => _DueDatePickerDialogState();
}

class _DueDatePickerDialogState extends State<DueDatePickerDialog> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _selectedDate = DateUtils.dateOnly(widget.initialDate);
  bool _inputMode = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  void _toggleEntryMode() {
    _formKey.currentState?.save();
    setState(() {
      _inputMode = !_inputMode;
      _autovalidateMode = AutovalidateMode.disabled;
    });
  }

  void _confirm() {
    final form = _formKey.currentState;
    if (form != null) {
      if (!form.validate()) {
        setState(() => _autovalidateMode = AutovalidateMode.always);
        return;
      }
      form.save();
    }
    Navigator.of(context).pop(_selectedDate);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pickerTheme = DatePickerTheme.of(context);
    final labels = MaterialLocalizations.of(context);
    final today = widget.today;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 360),
      backgroundColor:
          pickerTheme.backgroundColor ?? theme.colorScheme.surfaceContainerHigh,
      shape:
          pickerTheme.shape ??
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(28)),
          ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          labels.datePickerHelpText,
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                labels.formatMediumDate(_selectedDate),
                                style: theme.textTheme.headlineMedium,
                              ),
                            ),
                            IconButton(
                              tooltip: _inputMode
                                  ? labels.calendarModeButtonLabel
                                  : labels.inputDateModeButtonLabel,
                              onPressed: _toggleEntryMode,
                              icon: Icon(
                                _inputMode
                                    ? Icons.calendar_today
                                    : Icons.edit_outlined,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: pickerTheme.dividerColor),
                  if (_inputMode)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                      child: Form(
                        key: _formKey,
                        autovalidateMode: _autovalidateMode,
                        child: InputDatePickerFormField(
                          initialDate: _selectedDate,
                          firstDate: widget.firstDate,
                          lastDate: widget.lastDate,
                          autofocus: true,
                          onDateSubmitted: (date) =>
                              setState(() => _selectedDate = date),
                          onDateSaved: (date) => _selectedDate = date,
                        ),
                      ),
                    )
                  else
                    CalendarDatePicker(
                      initialDate: _selectedDate,
                      firstDate: widget.firstDate,
                      lastDate: widget.lastDate,
                      currentDate: today,
                      onDateChanged: (date) =>
                          setState(() => _selectedDate = date),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Row(
              children: [
                TextButton(
                  onPressed:
                      today.isBefore(widget.firstDate) ||
                          today.isAfter(widget.lastDate)
                      ? null
                      : () => Navigator.of(context).pop(today),
                  child: const Text('Today'),
                ),
                Expanded(
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        style: pickerTheme.cancelButtonStyle,
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(labels.cancelButtonLabel),
                      ),
                      TextButton(
                        style: pickerTheme.confirmButtonStyle,
                        onPressed: _confirm,
                        child: Text(labels.okButtonLabel),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
