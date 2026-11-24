// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/amount_suggest.dart';
import '../../core/money_format.dart';
import '../../core/strings.dart';

/// Money input in dong: digits only, shown as `1.250.000`, with quick-pick
/// chips from [suggestAmounts]. Reports the parsed value through [onChanged].
class AmountField extends StatefulWidget {
  const AmountField({
    super.key,
    required this.onChanged,
    this.validator,
    this.label = S.amount,
    this.helperText,
    this.enabled = true,
    this.initialValue,
  });

  final ValueChanged<int?> onChanged;

  /// Receives the parsed amount (null when empty).
  final String? Function(int? value)? validator;
  final String label;
  final String? helperText;
  final bool enabled;

  /// Pre-filled amount (e.g. read from a receipt). To replace the value
  /// later, rebuild the field with a new key. No suggestion chips are shown
  /// until the user edits it (suggestions are for a number being typed).
  final int? initialValue;

  @override
  State<AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<AmountField> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialValue;
    if (initial != null && initial > 0) {
      _controller.text = formatAmount(initial);
      _lastText = _controller.text;
      _edited = false;
    }
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _lastText = '';

  /// False while the field still shows [AmountField.initialValue] untouched.
  bool _edited = true;

  void _onTextChanged() {
    if (_controller.text == _lastText) return;
    _lastText = _controller.text;
    setState(() => _edited = true);
    widget.onChanged(parseMoney(_controller.text));
  }

  void _pick(int amount) {
    final text = formatAmount(amount);
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _edited
        ? suggestAmounts(_controller.text)
        : const <int>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _controller,
          enabled: widget.enabled,
          keyboardType: TextInputType.number,
          inputFormatters: [ThousandsInputFormatter()],
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: S.amountHint,
            helperText: widget.helperText,
            suffixText: S.currencySuffix,
          ),
          validator: widget.validator == null
              ? null
              : (text) => widget.validator!(parseMoney(text ?? '')),
        ),
        if (suggestions.isNotEmpty && widget.enabled) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final amount in suggestions)
                ActionChip(
                  label: Text(formatAmount(amount)),
                  onPressed: () => _pick(amount),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Keeps only digits (max 13) and regroups them as `1.250.000`.
class ThousandsInputFormatter extends TextInputFormatter {
  static const int maxDigits = 13;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.length > maxDigits) return oldValue;
    final text = digits.isEmpty ? '' : formatAmount(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
