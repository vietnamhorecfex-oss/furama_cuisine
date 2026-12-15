import 'package:flutter/material.dart';

import '../api.dart';
import '../l10n.dart';
import '../motion.dart';
import '../state.dart';
import '../ui.dart';
import '../util.dart';
import 'home.dart' show PrivacyLink;

void openBooking(
  BuildContext context, {
  String? restaurantId,
  int? offerId,
  String? date,
  String? time,
}) {
  if (!app.restaurants.any((r) => r['bookingEnabled'] == true)) return;
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => BookingScreen(
        restaurantId: restaurantId,
        offerId: offerId,
        date: date,
        time: time,
      ),
    ),
  );
}

/// Step 1: restaurant, date, party and sitting, from GET /api/availability (never cached, as on the web).
class BookingScreen extends StatefulWidget {
  const BookingScreen({
    super.key,
    this.restaurantId,
    this.offerId,
    this.date,
    this.time,
  });
  final String? restaurantId;
  final int? offerId;

  /// A day and a sitting already chosen on the home screen; dropped when they have gone since.
  final String? date;
  final String? time;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late String _restaurant;
  Json? _calendar;
  Json? _day;
  bool _failed = false;
  String? _date;
  int _guests = 2;
  bool _more =
      true; // the last tap added a guest: the number comes up, else down
  String? _meal;
  String? _time;
  late String? _wanted = widget.time;
  int _seq = 0;

  List<Json> get _bookable =>
      app.restaurants.where((r) => r['bookingEnabled'] == true).toList();

  @override
  void initState() {
    super.initState();
    final wanted = app.restaurant(widget.restaurantId);
    _restaurant =
        (wanted?['bookingEnabled'] == true ? wanted! : _bookable.first)['id']
            as String;
    _loadCalendar();
  }

  /// Answers to an older choice are dropped: only the latest request may set the screen.
  Future<T?> _latest<T>(Future<T> request) async {
    final mine = ++_seq;
    try {
      final value = await request;
      return mine == _seq && mounted ? value : null;
    } catch (_) {
      if (mine == _seq && mounted) setState(() => _failed = true);
      return null;
    }
  }

  Future<void> _loadCalendar() async {
    setState(
      () => (_calendar = null, _day = null, _failed = false, _time = null),
    );
    final cal = await _latest(loadCalendar(_restaurant, app.lang));
    if (cal == null) return;
    final days = (cal['days'] as List).cast<Json>();
    final free = days.where((d) => d['state'] == 'open');
    final open =
        free.where((d) => d['date'] == widget.date).firstOrNull ??
        free.firstOrNull ??
        days.firstOrNull;
    setState(() {
      _calendar = cal;
      _date = open?['date'] as String?;
      _guests = _guests.clamp(1, cal['maxParty'] as int);
    });
    if (_date != null) await _loadDay();
  }

  Future<void> _loadDay() async {
    setState(() => (_day = null, _failed = false, _time = null));
    final day = await _latest(loadDay(_restaurant, _date!, _guests, app.lang));
    if (day == null) return;
    final periods = mealGroups(day['periods'] as List);
    bool usable(Json p) =>
        p['closed'] != true &&
        (p['slots'] as List).any((s) => s['bookable'] == true);
    setState(() {
      _day = day;
      if (!periods.any((p) => p['meal'] == _meal && usable(p))) {
        _meal =
            (periods.where(usable).firstOrNull ?? periods.firstOrNull)?['meal']
                as String?;
      }
      final wanted = periods
          .where(
            (p) => (p['slots'] as List).any(
              (s) => s['time'] == _wanted && s['bookable'] == true,
            ),
          )
          .firstOrNull;
      if (wanted != null && _date == widget.date) {
        _meal = wanted['meal'] as String;
        _time = _wanted;
      }
      _wanted = null;
    });
  }

  void _pickRestaurant() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      showDragHandle: true,
      sheetAnimationStyle: const AnimationStyle(
        curve: easeOut,
        duration: Duration(milliseconds: 360),
        reverseDuration: brisk,
      ),
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Semantics(
                  header: true,
                  child: Text(t('choose_restaurant'), style: serif(26)),
                ),
              ),
              for (final r in _bookable)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 4,
                  ),
                  leading: Pic(r['image'], width: 48, height: 48),
                  title: Text(r['name'] as String, style: serif(19)),
                  subtitle: Text(r['type'] as String? ?? '', style: softText),
                  selected: r['id'] == _restaurant,
                  trailing: r['id'] == _restaurant
                      ? const Icon(Icons.check, color: green)
                      : null,
                  onTap: () {
                    Navigator.pop(sheet);
                    if (r['id'] != _restaurant) {
                      _restaurant = r['id'] as String;
                      _loadCalendar();
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = app.restaurant(_restaurant)!;
    final cal = _calendar;
    final day = _day;
    final maxParty = cal?['maxParty'] as int? ?? 10;
    final group = cal?['groupPhone'] as Json?;
    final periods = mealGroups((day?['periods'] as List?) ?? const []);
    final period = periods.where((p) => p['meal'] == _meal).firstOrNull;
    final slots = ((period?['slots'] as List?) ?? const []).cast<Json>();
    final anyBookable = periods.any(
      (p) => (p['slots'] as List).any((s) => s['bookable'] == true),
    );

    final when = _date == null
        ? ''
        : '${shortDate(_date!, app.lang)} · ${_time ?? '--:--'} · ${t('guests_n', {'n': _guests})}';

    return Scaffold(
      body: Column(
        children: [
          PageHeader(t('book'), note: t('step1'), back: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 20),
              children: [
                _Pad(
                  Panel(
                    padding: const EdgeInsets.all(10),
                    onTap: _pickRestaurant,
                    child: Row(
                      children: [
                        Pic(r['image'], width: 52, height: 52),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(r['name'] as String, style: serif(19)),
                        ),
                        const SizedBox(width: 8),
                        Text(caps(t('change')), style: small()),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                if (_failed)
                  _Pad(
                    Column(
                      children: [
                        Text(
                          app.errorText('network', {
                            if (group != null) 'phone': group['display'],
                          }),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        ActionButton(
                          t('retry'),
                          outlined: true,
                          onPressed: cal == null ? _loadCalendar : _loadDay,
                        ),
                      ],
                    ),
                  )
                else if (cal == null)
                  const _Loading()
                else ...[
                  _Pad(_Label(t('date'))),
                  const SizedBox(height: 12),
                  Rail(
                    gap: 8,
                    children: [
                      for (final d in (cal['days'] as List).cast<Json>())
                        _DayCell(
                          d,
                          selected: d['date'] == _date,
                          onTap: () {
                            _date = d['date'] as String;
                            _loadDay();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _Pad(
                    Row(
                      children: [
                        Expanded(child: _Label(t('guests'))),
                        _Step(
                          Icons.remove,
                          t('fewer_guests'),
                          _guests > 1
                              ? () {
                                  _guests--;
                                  _more = false;
                                  _loadDay();
                                }
                              : null,
                        ),
                        SizedBox(
                          width: 56,
                          child: Semantics(
                            liveRegion: true,
                            label: t('guests_n', {'n': _guests}),
                            excludeSemantics: true,
                            child: ClipRect(
                              child: Swap(
                                from: Offset(0, _more ? .7 : -.7),
                                child: Text(
                                  '$_guests',
                                  key: ValueKey(_guests),
                                  textAlign: TextAlign.center,
                                  style: serif(24),
                                ),
                              ),
                            ),
                          ),
                        ),
                        _Step(
                          Icons.add,
                          t('more_guests'),
                          _guests < maxParty
                              ? () {
                                  _guests++;
                                  _more = true;
                                  _loadDay();
                                }
                              : null,
                        ),
                      ],
                    ),
                  ),
                  if (group != null)
                    _Pad(
                      InkWell(
                        onTap: () => openLink('tel:${group['tel']}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            t('big_group', {
                              'max': maxParty,
                              'phone': group['display'],
                            }),
                            style: softText.copyWith(
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  _Pad(_Label(t('time'))),
                  const SizedBox(height: 12),
                  if (day == null)
                    const _Loading()
                  else if (!anyBookable)
                    _Pad(
                      Panel(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          [
                            t('no_slots'),
                            day['reason'],
                          ].whereType<String>().join('\n'),
                        ),
                      ),
                    )
                  else ...[
                    _Pad(
                      Row(
                        children: [
                          for (final p in periods)
                            Expanded(
                              child: Choice(
                                t('meal_${p['meal']}'),
                                selected: p['meal'] == _meal,
                                onTap: p['closed'] == true
                                    ? null
                                    : () => setState(
                                        () => (
                                          _meal = p['meal'] as String,
                                          _time = null,
                                        ),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _Pad(
                      period?['closed'] == true
                          ? Text(
                              period?['reason'] as String? ?? t('day_closed'),
                              style: softText,
                            )
                          : LayoutBuilder(
                              // Another day, party or meal brings another set of times: they come in one by one.
                              key: ValueKey('$_date $_guests $_meal'),
                              builder: (context, box) => Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final (i, s) in slots.indexed)
                                    Reveal(
                                      index: i,
                                      from: const Offset(0, 8),
                                      child: ConstrainedBox(
                                        // Four to a row, wider when large text needs it.
                                        constraints: BoxConstraints(
                                          minWidth:
                                              (box.maxWidth - 24) / 4 - .01,
                                        ),
                                        child: Choice(
                                          s['time'] as String,
                                          selected: s['time'] == _time,
                                          strike: s['block'] == 'full',
                                          onTap: s['bookable'] == true
                                              ? () => setState(
                                                  () => _time =
                                                      s['time'] as String,
                                                )
                                              : null,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          BottomBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Swap(
                  from: const Offset(0, .3),
                  child: Text(when, key: ValueKey(when), style: softText),
                ),
                const SizedBox(height: 10),
                ActionButton(
                  t(_time == null ? 'pick_time' : 'continue'),
                  onPressed: _time == null
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ContactScreen(
                              booking: {
                                'restaurantId': _restaurant,
                                'restaurantName': r['name'],
                                'date': _date,
                                'time': _time,
                                'guests': _guests,
                                'offerId': widget.restaurantId == _restaurant
                                    ? widget.offerId
                                    : null,
                                'maxParty': maxParty,
                                'groupPhone': group?['display'],
                              },
                            ),
                          ),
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

class _Pad extends StatelessWidget {
  const _Pad(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: child,
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Eyebrow(text));
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _Step extends StatelessWidget {
  const _Step(this.icon, this.label, this.onPressed);
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    icon: Icon(icon, size: 20),
    style: IconButton.styleFrom(
      foregroundColor: green,
      disabledForegroundColor: disabled,
      backgroundColor: Colors.white,
      fixedSize: const Size(48, 48),
      shape: const RoundedRectangleBorder(),
      side: BorderSide(color: onPressed == null ? line : fieldLine),
    ),
  );
}

/// A day of the calendar: weekday, number, and "Closed" or "Full" when it cannot be booked.
class _DayCell extends StatelessWidget {
  const _DayCell(this.d, {required this.selected, required this.onTap});
  final Json d;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = d['date'] as String;
    final open = d['state'] == 'open';
    final tag = open
        ? null
        : t(d['state'] == 'closed' ? 'day_closed' : 'day_full');
    final color = selected ? onGreen : (open ? ink : disabled);
    return Semantics(
      button: true,
      selected: selected,
      enabled: open,
      label: [shortDate(date, app.lang), tag].whereType<String>().join(', '),
      excludeSemantics: true,
      onTap: open ? onTap : null,
      child: ChoiceBox(
        selected: selected,
        onTap: open ? onTap : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 60, minHeight: 78),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 2,
              children: [
                Text(
                  weekday(date, app.lang),
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '${DateTime.parse(date).day}',
                  style: serif(24, color: color),
                ),
                if (tag != null)
                  Text(tag, style: const TextStyle(color: soft, fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Step 2: who is coming, the consent the web asks for, and POST /api/reservations.
class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key, required this.booking});
  final Json booking;

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final _form = GlobalKey<FormState>();
  final _consentBox = GlobalKey();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _note = TextEditingController();
  bool _consent = false;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    final wrong = _form.currentState!.validateGranularly();
    if (wrong.isNotEmpty) {
      await Scrollable.ensureVisible(wrong.first.context, alignment: .2);
      return;
    }
    final b = widget.booking;
    final params = {
      'restaurant': b['restaurantName'],
      'max': b['maxParty'],
      if (b['groupPhone'] != null) 'phone': b['groupPhone'],
    };
    if (!_consent) {
      setState(() => _error = app.errorText('consent_required', params));
      return Scrollable.ensureVisible(_consentBox.currentContext!);
    }
    // One request at a time: the button stays off until the answer (and the server's duplicate check backs it).
    setState(() => (_sending = true, _error = null));
    final res = await submitBooking({
      'restaurant': b['restaurantId'],
      'date': b['date'],
      'time': b['time'],
      'guests': b['guests'],
      'name': _name.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      'note': _note.text.trim(),
      'locale': app.lang,
      'consent': true,
      'consentVersion': app.policy['version'],
      'consentLocale': app.policy['locale'],
      'honeypot': '',
      if (b['offerId'] != null) 'offerId': b['offerId'],
    });
    if (!mounted) return;
    if (res['ok'] == true) {
      final data = res['data'] as Json;
      final saved = {
        'reference': data['reference'],
        'status': data['status'],
        'date': data['date'],
        'time': b['time'],
        'guests': b['guests'],
        'restaurantId': b['restaurantId'],
        'restaurantName': b['restaurantName'],
      };
      await app.saveBooking(saved);
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => ConfirmedScreen(saved)),
          (route) => route.isFirst,
        );
      }
    } else {
      setState(() {
        _sending = false;
        _error = app.errorText(res['code'] as String? ?? 'unknown', {
          ...params,
          ...?(res['params'] as Json?),
        });
      });
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    required int maxLength,
    TextInputType? keyboard,
    String? autofill,
    TextCapitalization capitalization = TextCapitalization.none,
    int lines = 1,
    String? Function(String)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    // One node for a screen reader: the label names the field.
    child: MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            decoration: const InputDecoration(counterText: ''),
            keyboardType: keyboard,
            autofillHints: autofill == null ? null : [autofill],
            textCapitalization: capitalization,
            textInputAction: lines == 1 ? TextInputAction.next : null,
            maxLines: lines,
            maxLength: maxLength,
            validator: check == null ? null : (v) => check(v ?? ''),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    return Scaffold(
      body: Column(
        children: [
          PageHeader(t('contact'), note: t('step2'), back: true),
          Expanded(
            child: Form(
              key: _form,
              // Not a ListView: a field scrolled out of one would skip its check.
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Panel(
                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                      child: Row(
                        children: [
                          Pic(
                            app.restaurant(
                              b['restaurantId'] as String,
                            )?['image'],
                            width: 48,
                            height: 48,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b['restaurantName'] as String,
                                  style: serif(19),
                                ),
                                Text(
                                  '${shortDate(b['date'] as String, app.lang)} · ${b['time']} · ${t('guests_n', {'n': b['guests']})}',
                                  style: softText,
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(caps(t('change')), style: small()),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    _field(
                      t('name'),
                      _name,
                      maxLength: 120,
                      autofill: AutofillHints.name,
                      capitalization: TextCapitalization.words,
                      check: (v) => validName(v) ? null : t('err_name'),
                    ),
                    _field(
                      t('phone'),
                      _phone,
                      maxLength: 40,
                      keyboard: TextInputType.phone,
                      autofill: AutofillHints.telephoneNumber,
                      check: (v) => validPhone(v) ? null : t('err_phone'),
                    ),
                    _field(
                      t('email'),
                      _email,
                      maxLength: 254,
                      keyboard: TextInputType.emailAddress,
                      autofill: AutofillHints.email,
                      check: (v) => validEmail(v) ? null : t('err_email'),
                    ),
                    _field(t('note'), _note, maxLength: 1000, lines: 3),
                    Material(
                      key: _consentBox,
                      color: sand,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (app.policy['notice'] != null)
                              Text(
                                app.policy['notice'] as String,
                                style: softText,
                              ),
                            CheckboxListTile(
                              value: _consent,
                              onChanged: (v) =>
                                  setState(() => _consent = v ?? false),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              horizontalTitleGap: 8,
                              title: Text(
                                (app.policy['consent'] as String?) ?? '',
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                ),
                              ),
                            ),
                            const PrivacyLink(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          BottomBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Reveal(
                    key: ValueKey(_error),
                    from: const Offset(0, 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: errorText,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ActionButton(
                  t(_sending ? 'sending' : 'send'),
                  onPressed: _sending ? null : _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Requested or confirmed (the restaurant's auto-confirm decides), with the FC- code.
class ConfirmedScreen extends StatelessWidget {
  const ConfirmedScreen(this.b, {super.key});
  final Json b;

  @override
  Widget build(BuildContext context) {
    final confirmed = b['status'] == 'confirmed';
    final r = app.restaurant(b['restaurantId'] as String?);
    final phone = r?['phone'] as Json?;
    final map = app.destination(r?['dest'] as String?)?['map'] as String?;

    Widget fact(String label, String value, {int flex = 3}) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: Eyebrow(label, size: 10)),
            const SizedBox(height: 4),
            // One line: Chinese and Japanese dates would break anywhere.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: serif(19)),
            ),
          ],
        ),
      ),
    );

    void leave(int tab) {
      app.goTab(tab);
      Navigator.pop(context);
    }

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
          child: Column(
            children: [
              DrawnMark(confirmed: confirmed),
              const SizedBox(height: 20),
              Reveal(
                index: 3,
                child: Column(
                  children: [
                    Eyebrow(
                      t(confirmed ? 'status_confirmed' : 'status_requested'),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      header: true,
                      child: Text(
                        t(confirmed ? 'title_confirmed' : 'title_requested'),
                        textAlign: TextAlign.center,
                        style: serif(32),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      t(confirmed ? 'lead_confirmed' : 'lead_requested'),
                      textAlign: TextAlign.center,
                      style: softText.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Reveal(
                index: 6,
                from: const Offset(0, 36),
                child: Panel(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Pic(r?['image'], width: 48, height: 48),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                b['restaurantName'] as String,
                                style: serif(20),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            fact(
                              t('date'),
                              shortDate(b['date'] as String, app.lang),
                              flex: 4,
                            ),
                            const VerticalDivider(width: 1),
                            fact(t('time'), b['time'] as String),
                            const VerticalDivider(width: 1),
                            fact(t('guests'), '${b['guests']}'),
                          ],
                        ),
                      ),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(child: Eyebrow(t('code'), size: 10)),
                            SelectableText(
                              b['reference'] as String,
                              style: small(size: 16, spacing: .1),
                            ),
                          ],
                        ),
                      ),
                      if (phone != null || map != null) ...[
                        const Divider(),
                        ActionCells([
                          if (phone != null)
                            (
                              Icons.call_outlined,
                              t('call'),
                              () => openLink('tel:${phone['tel']}'),
                            ),
                          if (map != null)
                            (
                              Icons.place_outlined,
                              t('map'),
                              () => openLink(map),
                            ),
                        ]),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                t('change_call'),
                textAlign: TextAlign.center,
                style: softText,
              ),
              const SizedBox(height: 28),
              ActionButton(t('see_mine'), onPressed: () => leave(3)),
              const SizedBox(height: 10),
              ActionButton(
                t('home_btn'),
                outlined: true,
                onPressed: () => leave(0),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
