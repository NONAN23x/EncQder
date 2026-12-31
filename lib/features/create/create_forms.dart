import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/qr_models.dart';
import '../../domain/qr_payload_codec.dart';
import '../../shared/qr/qr_display.dart';
import '../../shared/qr/qr_style.dart';

typedef QrPreviewCallback = void Function(String data, QrKind kind);

class TextQrForm extends StatefulWidget {
  const TextQrForm({super.key, this.initial, required this.onPreview});

  final String? initial;
  final QrPreviewCallback onPreview;

  @override
  State<TextQrForm> createState() => _TextQrFormState();
}

class _TextQrFormState extends State<TextQrForm> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bytes = utf8.encode(_controller.text).length;
    final valid = bytes <= 2953 && _controller.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          minLines: 3,
          maxLines: 7,

          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            counterText: '$bytes / 2953 bytes',
            errorText: bytes > 2953
                ? 'Shorten the text to fit one QR code.'
                : null,
            labelText: 'Text or URL',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: !valid
              ? null
              : () => widget.onPreview(_controller.text, QrKind.text),
          icon: const Icon(Icons.qr_code_rounded),
          label: const Text('Preview QR code'),
        ),
        if (valid) _Live(data: _controller.text),
      ],
    );
  }
}

class WifiQrForm extends StatefulWidget {
  const WifiQrForm({super.key, required this.onPreview});

  final QrPreviewCallback onPreview;

  @override
  State<WifiQrForm> createState() => _WifiQrFormState();
}

class _WifiQrFormState extends State<WifiQrForm> {
  final _ssid = TextEditingController();
  final _password = TextEditingController();
  WifiSecurity _security = WifiSecurity.wpa;
  String? _error;

  @override
  void dispose() {
    _ssid.dispose();
    _password.dispose();
    super.dispose();
  }

  String _encoded() {
    final payload = WifiPayload(
      ssid: _ssid.text,
      password: _security == WifiSecurity.open ? null : _password.text,
      security: _security,
    );
    return QrPayloadCodec.encodeWifi(payload);
  }

  String? _liveData() {
    try {
      return _encoded();
    } on ArgumentError {
      return null;
    }
  }

  void _preview() {
    try {
      final encoded = _encoded();
      setState(() => _error = null);
      widget.onPreview(encoded, QrKind.wifi);
    } on ArgumentError catch (error) {
      setState(() => _error = error.message?.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _ssid,
          maxLength: 256,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Network name (SSID)'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<WifiSecurity>(
          initialValue: _security,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Security'),
          items: const [
            DropdownMenuItem(
              value: WifiSecurity.wpa,
              child: Text('WPA/WPA2/WPA3'),
            ),
            DropdownMenuItem(value: WifiSecurity.wep, child: Text('WEP')),
            DropdownMenuItem(
              value: WifiSecurity.open,
              child: Text('Open network'),
            ),
          ],
          onChanged: (value) => setState(() => _security = value!),
        ),
        if (_security != WifiSecurity.open) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            onChanged: (_) => setState(() => _error = null),
            obscureText: true,
            maxLength: 512,
            decoration: InputDecoration(
              labelText: 'Password',
              errorText: _error,
            ),
          ),
        ],
        if (_security == WifiSecurity.open && _error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _ssid.text.trim().isEmpty ? null : _preview,
          icon: const Icon(Icons.qr_code_rounded),
          label: const Text('Preview Wi-Fi QR code'),
        ),
        if (_liveData() case final data?) _Live(data: data),
      ],
    );
  }
}

class UpiQrForm extends StatefulWidget {
  const UpiQrForm({
    super.key,
    required this.onPreview,
    required this.suggestions,
    required this.onForgetSuggestion,
  });

  final QrPreviewCallback onPreview;
  final List<String> suggestions;
  final ValueChanged<String> onForgetSuggestion;

  @override
  State<UpiQrForm> createState() => _UpiQrFormState();
}

class _UpiQrFormState extends State<UpiQrForm> {
  final _vpa = TextEditingController();
  final _vpaFocus = FocusNode();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _vpa.addListener(_onVpaChanged);
  }

  @override
  void dispose() {
    _vpa.removeListener(_onVpaChanged);
    _vpa.dispose();
    _vpaFocus.dispose();
    _name.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onVpaChanged() {
    setState(() => _error = null);
  }

  String _encoded() {
    final payload = UpiPayload(
      payeeAddress: _vpa.text.trim(),
      payeeName: _name.text.trim().isEmpty ? null : _name.text.trim(),
      amount: _amount.text.trim().isEmpty ? null : _amount.text.trim(),
      transactionNote: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    return QrPayloadCodec.encodeUpi(payload);
  }

  String? _liveData() {
    try {
      return _encoded();
    } on ArgumentError {
      return null;
    }
  }

  void _preview() {
    try {
      final encoded = _encoded();
      setState(() => _error = null);
      widget.onPreview(encoded, QrKind.upi);
    } on ArgumentError catch (error) {
      setState(() => _error = error.message?.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RawAutocomplete<String>(
          textEditingController: _vpa,
          focusNode: _vpaFocus,
          optionsBuilder: (value) {
            final query = value.text.toLowerCase();
            return widget.suggestions.where(
              (candidate) =>
                  query.isEmpty || candidate.toLowerCase().contains(query),
            );
          },
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
            return TextField(
              controller: controller,
              focusNode: focusNode,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username],
              decoration: InputDecoration(
                labelText: 'UPI ID',
                hintText: 'name@bank',
                errorText: _error,
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            final values = options.toList();
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: 240,
                    maxWidth: 420,
                  ),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: values.length,
                    itemBuilder: (context, index) {
                      final value = values[index];
                      return ListTile(
                        title: Text(value),
                        onTap: () => onSelected(value),
                        trailing: IconButton(
                          tooltip: 'Forget $value',
                          onPressed: () => widget.onForgetSuggestion(value),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          onChanged: (_) => setState(() => _error = null),
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Payee name (optional)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          onChanged: (_) => setState(() => _error = null),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*(?:\.\d{0,2})?')),
          ],
          decoration: const InputDecoration(
            labelText: 'Amount (optional)',
            prefixText: '₹ ',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          onChanged: (_) => setState(() => _error = null),
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _vpa.text.trim().isEmpty ? null : _preview,
          icon: const Icon(Icons.qr_code_rounded),
          label: const Text('Preview payment QR code'),
        ),
        if (_liveData() case final data?) _Live(data: data),
      ],
    );
  }
}

class _Live extends StatefulWidget {
  const _Live({required this.data});
  final String data;
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  Timer? timer;
  String? value;
  @override
  void initState() {
    super.initState();
    schedule();
  }

  @override
  void didUpdateWidget(_Live oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) schedule();
  }

  void schedule() {
    timer?.cancel();
    final data = widget.data;
    timer = Timer(const Duration(milliseconds: 175), () {
      if (mounted) setState(() => value = data);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    QrStyle.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => value == null
      ? const SizedBox(height: 192)
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: IgnorePointer(
            ignoring: value != widget.data,
            child: Center(
              child: RepaintBoundary(child: QrDisplay(data: value!, size: 180)),
            ),
          ),
        );
}
