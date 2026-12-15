import 'package:flutter/material.dart';

import '../api.dart';
import '../l10n.dart';
import '../member.dart';
import '../motion.dart';
import '../state.dart';
import '../ui.dart';
import '../util.dart';
import 'home.dart';

/// The app's words for a refusal of the member routes.
String _refusal(Object e) => t(switch (e is ApiError ? e.code : null) {
  'wrong_code' => 'err_code',
  'expired_code' => 'err_code_old',
  'wait' => 'err_wait',
  'too_many_requests' => 'err_many',
  _ => 'err_try',
});

/// A form of one screen: its fields, then the bar with the error and the button, off while it is being sent.
class _FormPage extends StatelessWidget {
  const _FormPage({
    required this.title,
    required this.form,
    required this.fields,
    required this.action,
    required this.sending,
    required this.error,
    required this.onSubmit,
  });
  final String title;
  final GlobalKey<FormState> form;
  final Widget fields;
  final String action;
  final bool sending;
  final String? error;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        PageHeader(title, back: true),
        Expanded(
          child: Form(
            key: form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: fields,
            ),
          ),
        ),
        BottomBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (error != null) FormError(error!),
              ActionButton(
                sending ? t('sending') : action,
                onPressed: sending ? null : onSubmit,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

enum _Step { address, code, profile }

/// Into the card: an address, the six digits sent to it, and for a newcomer a name and the consent.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _to = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  late final _channels = ((app.members?['channels'] as List?) ?? const [])
      .cast<String>();
  late String _channel = _channels.firstOrNull ?? 'email';
  _Step _step = _Step.address;
  bool _consent = false;
  bool _sending = false;
  String? _error;

  bool get _byEmail => _channel == 'email';

  @override
  void dispose() {
    for (final c in [_to, _code, _name, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _try(Future<void> Function() send) async {
    if (_sending) return;
    setState(() => (_sending = true, _error = null));
    try {
      await send();
    } catch (e) {
      final code = e is ApiError ? e.code : null;
      if (code == 'profile_needed') {
        _step = _Step.profile;
      } else {
        // The code ran out while the profile was being typed: what was typed waits for the next one.
        if (code == 'expired_code') _step = _Step.code;
        _error = _refusal(e);
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _sendCode() async {
    await member.requestCode(_channel, _to.text.trim());
    _code.clear();
    _step = _Step.code;
  }

  Future<void> _enter() async {
    await member.signIn(
      _channel,
      _to.text.trim(),
      _code.text.trim(),
      // Agreed and typed once already (the first code ran out): not asked again.
      _consent
          ? {'name': _name.text.trim(), 'phone': _phone.text.trim()}
          : null,
    );
    if (mounted) Navigator.pop(context);
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (_step == _Step.profile && !_consent) {
      return setState(() => _error = t('err_consent'));
    }
    _try(_step == _Step.address ? _sendCode : _enter);
  }

  Widget _words(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Text(text, style: softText.copyWith(fontSize: 14)),
  );

  Widget _address() => Column(
    key: const ValueKey(_Step.address),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _words(t('signin_d')),
      // Only a choice once the web has more than one way to send a code (lib/server/member/channels.ts).
      if (_channels.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Wrap(
            spacing: 8,
            children: [
              for (final c in _channels)
                Choice(
                  const {'zalo': 'Zalo', 'sms': 'SMS'}[c] ?? 'Email',
                  selected: c == _channel,
                  onTap: () => setState(() {
                    _channel = c;
                    _to.clear();
                  }),
                ),
            ],
          ),
        ),
      Field(
        key: ValueKey(_channel),
        _byEmail ? 'Email' : t('phone'),
        _to,
        maxLength: 254,
        keyboard: _byEmail ? TextInputType.emailAddress : TextInputType.phone,
        autofill: _byEmail
            ? AutofillHints.email
            : AutofillHints.telephoneNumber,
        check: (v) => _byEmail
            ? (v.trim().isNotEmpty && validEmail(v) ? null : t('err_email'))
            : (validPhone(v) ? null : t('err_phone')),
      ),
    ],
  );

  Widget _digits() => Column(
    key: const ValueKey(_Step.code),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _words(t('code_sent', {'to': _to.text.trim()})),
      Field(
        t('code_label'),
        _code,
        maxLength: 6,
        keyboard: TextInputType.number,
        autofill: AutofillHints.oneTimeCode,
        autofocus: true,
        check: (v) =>
            RegExp(r'^\d{6}$').hasMatch(v.trim()) ? null : t('err_code'),
      ),
      TextButton(
        onPressed: _sending ? null : () => _try(_sendCode),
        child: Text(t('resend')),
      ),
    ],
  );

  Widget _profile() => Column(
    key: const ValueKey(_Step.profile),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _NameField(_name),
      if (_byEmail) _PhoneField(_phone),
      Material(
        color: sand,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Consent(
                (app.members?['consent'] as String?) ?? '',
                value: _consent,
                onChanged: (v) => setState(() => _consent = v),
              ),
              const PrivacyLink(),
            ],
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => PopScope(
    // Once a code was asked for, back goes to the address, not out.
    canPop: _step == _Step.address,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) setState(() => (_step = _Step.address, _error = null));
    },
    child: _FormPage(
      title: t(_step == _Step.profile ? 'profile_h' : 'signin_h'),
      form: _form,
      fields: Swap(
        child: switch (_step) {
          _Step.address => _address(),
          _Step.code => _digits(),
          _Step.profile => _profile(),
        },
      ),
      action: t(switch (_step) {
        _Step.address => 'code_send',
        _Step.code => 'continue',
        _Step.profile => 'join_done',
      }),
      sending: _sending,
      error: _error,
      onSubmit: _submit,
    ),
  );
}

class _NameField extends StatelessWidget {
  const _NameField(this.controller);
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Field(
    t('name'),
    controller,
    maxLength: 120,
    autofill: AutofillHints.name,
    capitalization: TextCapitalization.words,
    check: (v) => validName(v) ? null : t('err_name'),
  );
}

class _PhoneField extends StatelessWidget {
  const _PhoneField(this.controller);
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Field(
    t('phone_opt'),
    controller,
    maxLength: 40,
    keyboard: TextInputType.phone,
    autofill: AutofillHints.telephoneNumber,
    check: (v) => v.trim().isEmpty || validPhone(v) ? null : t('err_phone'),
  );
}

/// The name and the phone on the card.
class EditScreen extends StatefulWidget {
  const EditScreen({super.key});

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(text: member.card?['name'] as String?);
  final _phone = TextEditingController(text: member.card?['phone'] as String?);
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => (_sending = true, _error = null));
    try {
      await member.update(_name.text.trim(), _phone.text.trim());
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => (_sending = false, _error = _refusal(e)));
    }
  }

  @override
  Widget build(BuildContext context) => _FormPage(
    title: t('edit'),
    form: _form,
    fields: Column(children: [_NameField(_name), _PhoneField(_phone)]),
    action: t('save'),
    sending: _sending,
    error: _error,
    onSubmit: _save,
  );
}
