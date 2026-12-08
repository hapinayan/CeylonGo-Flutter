import 'dart:async';

import 'package:flutter/material.dart';

import '../services/availability_suggestions_service.dart';

class AvailabilitySuggestions extends StatefulWidget {
  final DateTime from;
  final DateTime until;
  final AlternativeSearch search;
  final AlternativeSearch? otherOptions;
  final bool showOtherOptionsEarly;
  final Duration? searchTimeout;
  final bool allowCancellation;
  final bool manualStart;
  final String startLabel;
  final String alternativesLabel;
  final ValueChanged<BookingAlternative> onSelected;

  const AvailabilitySuggestions({
    super.key,
    required this.from,
    required this.until,
    required this.search,
    this.otherOptions,
    this.showOtherOptionsEarly = false,
    this.searchTimeout,
    this.allowCancellation = false,
    this.manualStart = false,
    this.startLabel = 'Find available dates',
    this.alternativesLabel = 'Check alternative packages or listings',
    required this.onSelected,
  });

  @override
  State<AvailabilitySuggestions> createState() =>
      _AvailabilitySuggestionsState();
}

class _AvailabilitySuggestionsState extends State<AvailabilitySuggestions> {
  late DateTime _start = widget.from;
  late DateTime _end = _windowEnd(_start);
  final _options = <BookingAlternative>[];
  StreamIterator<BookingAlternative>? _cursor;
  bool _busy = false;
  bool _failed = false;
  bool _exhausted = false;
  bool _alternate = false;
  bool _stopped = false;
  bool _timedOut = false;
  late bool _started = !widget.manualStart;
  int _generation = 0;
  final _seen = <(int?, int?, int?, int?, DateTime)>{};

  DateTime _windowEnd(DateTime start) {
    final end = start.add(const Duration(days: 30));
    return end.isBefore(widget.until) ? end : widget.until;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _started) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _generation++;
    unawaited(_cursor?.cancel());
    super.dispose();
  }

  Future<void> _load() async {
    if (_busy) return;
    if (!_started) setState(() => _started = true);
    if (!_start.isBefore(_end)) {
      setState(() => _exhausted = true);
      return;
    }
    final generation = _generation;
    bool cancelled() => !mounted || generation != _generation;
    final search = _alternate ? widget.otherOptions! : widget.search;
    final cursor = _cursor ??= StreamIterator(search(_start, _end, cancelled));
    setState(() {
      _busy = true;
      _failed = false;
      _timedOut = false;
      _stopped = false;
    });
    final clock = Stopwatch()..start();
    try {
      var added = 0;
      while (added < 3 && !cancelled()) {
        final limit = widget.searchTimeout;
        final remaining = limit == null ? null : limit - clock.elapsed;
        if (remaining != null && remaining <= Duration.zero) {
          throw TimeoutException('Availability search timed out');
        }
        final next = cursor.moveNext();
        if (!(await (remaining == null ? next : next.timeout(remaining)))) {
          if (!cancelled()) setState(() => _exhausted = true);
          break;
        }
        if (cancelled()) return;
        final option = cursor.current;
        if (_seen.add((
          option.listingId,
          option.packageId,
          option.slotId,
          option.roomId,
          option.startsAt ?? option.day,
        ))) {
          setState(() => _options.add(option));
          added++;
        }
      }
    } catch (error) {
      if (!cancelled()) {
        _stopSearch(timedOut: error is TimeoutException, failed: true);
      }
    } finally {
      if (!cancelled()) setState(() => _busy = false);
    }
  }

  void _stopSearch({bool timedOut = false, bool failed = false}) {
    _generation++;
    unawaited(_cursor?.cancel());
    setState(() {
      _cursor = null;
      _busy = false;
      _failed = failed;
      _timedOut = timedOut;
      _stopped = !failed;
    });
  }

  void _changeWindow({bool alternate = false}) {
    _generation++;
    unawaited(_cursor?.cancel());
    setState(() {
      _cursor = null;
      _exhausted = false;
      _alternate = alternate || _alternate;
      if (alternate) {
        _start = widget.from;
        _end = _windowEnd(_start);
        _options.clear();
        _seen.clear();
      } else {
        _start = _end;
        _end = _windowEnd(_start);
      }
    });
    unawaited(_load());
  }

  String _caption(BuildContext context, BookingAlternative option) {
    final l10n = MaterialLocalizations.of(context);
    final date = l10n.formatMediumDate(option.day);
    String time(DateTime date) => l10n.formatTimeOfDay(
      TimeOfDay.fromDateTime(
        date.toUtc().add(const Duration(hours: 5, minutes: 30)),
      ),
    );
    if (option.startsAt case final start?) {
      final end = option.endsAt!;
      final endDate = colomboDay(end) == option.day
          ? ''
          : ' ${l10n.formatMediumDate(colomboDay(end))}';
      return '$date · ${time(start)} – ${time(end)}$endDate (Sri Lanka)';
    }
    if (option.checkOut case final checkout?) {
      return '$date – ${l10n.formatMediumDate(checkout)}';
    }
    return date;
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return Wrap(
        spacing: 8,
        children: [
          TextButton(onPressed: _load, child: Text(widget.startLabel)),
          if (widget.otherOptions != null)
            TextButton(
              onPressed: () => _changeWindow(alternate: true),
              child: Text(widget.alternativesLabel),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          _alternate
              ? 'Alternative packages or listings'
              : 'Next available dates',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        for (final option in _options)
          Card(
            child: ListTile(
              dense: true,
              title: Text(option.label ?? _caption(context, option)),
              subtitle: option.label == null
                  ? null
                  : Text(_caption(context, option)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => widget.onSelected(option),
            ),
          ),
        if (_busy) ...[
          const LinearProgressIndicator(),
          if (widget.allowCancellation)
            TextButton(
              onPressed: () => _stopSearch(),
              child: const Text('Cancel search'),
            ),
        ],
        if (_failed) ...[
          Text(
            _timedOut
                ? 'Availability search timed out.'
                : 'Could not check alternative dates.',
          ),
          TextButton(onPressed: _load, child: const Text('Retry alternatives')),
        ],
        if (_stopped)
          TextButton(onPressed: _load, child: const Text('Resume search')),
        if (!_busy &&
            !_failed &&
            !_stopped &&
            !_exhausted &&
            _options.isNotEmpty)
          TextButton(
            onPressed: _load,
            child: const Text('View More Available Dates'),
          ),
        if (_exhausted) ...[
          if (_options.isEmpty)
            Text(
              _end.isBefore(widget.until)
                  ? 'No suitable availability in this search window.'
                  : 'No suitable availability found within the searched dates.',
            ),
          if (_end.isBefore(widget.until))
            TextButton(
              onPressed: _changeWindow,
              child: const Text('Search the next 30 days'),
            ),
        ],
        if (!_alternate &&
            widget.otherOptions != null &&
            (_exhausted || (widget.showOtherOptionsEarly && !_busy)))
          TextButton(
            onPressed: () => _changeWindow(alternate: true),
            child: Text(widget.alternativesLabel),
          ),
      ],
    );
  }
}
