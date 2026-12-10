import 'dart:math';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../services/provider_api_service.dart';

class VendorArtisanOperationsScreen extends StatefulWidget {
  final int listingId;
  final String listingTitle;
  final String accessToken;

  const VendorArtisanOperationsScreen({
    super.key,
    required this.listingId,
    required this.listingTitle,
    required this.accessToken,
  });

  @override
  State<VendorArtisanOperationsScreen> createState() =>
      _VendorArtisanOperationsScreenState();
}

class _VendorArtisanOperationsScreenState
    extends State<VendorArtisanOperationsScreen> {
  final _api = ProviderApiService();
  final _weekdays = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  bool _isLoading = true;
  bool _isSavingSettings = false;
  bool _isSavingSlot = false;
  bool _isPaying = false;
  bool _showAddSlotForm = false;
  String? _error;

  String _visitMode = 'walk_in';
  List<String> _openingDays = [];
  final _openTimeCtrl = TextEditingController();
  final _closeTimeCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();

  List<Map<String, dynamic>> _slots = [];
  final _slotDateCtrl = TextEditingController();
  final _slotStartCtrl = TextEditingController(text: '09:00');
  final _slotEndCtrl = TextEditingController(text: '11:00');
  final _slotMaxCtrl = TextEditingController(text: '5');

  Map<String, dynamic>? _subscription;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _openTimeCtrl.dispose();
    _closeTimeCtrl.dispose();
    _instructionsCtrl.dispose();
    _slotDateCtrl.dispose();
    _slotStartCtrl.dispose();
    _slotEndCtrl.dispose();
    _slotMaxCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.getArtisanVisitSettings(widget.accessToken, widget.listingId),
        _api.getArtisanSlots(widget.accessToken, widget.listingId),
        _api.getArtisanSubscription(widget.accessToken, widget.listingId),
      ]);
      final vs = results[0] as Map<String, dynamic>;
      final slots = results[1] as List<Map<String, dynamic>>;
      final sub = results[2] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _visitMode = (vs['visit_mode'] ?? 'walk_in').toString();
        _openingDays = (vs['opening_days'] is List)
            ? (vs['opening_days'] as List).map((e) => e.toString()).toList()
            : [];
        _openTimeCtrl.text = (vs['opening_time'] ?? '').toString();
        _closeTimeCtrl.text = (vs['closing_time'] ?? '').toString();
        _instructionsCtrl.text = (vs['visitor_instructions'] ?? '').toString();
        _slots = slots;
        _subscription = sub;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _saveVisitSettings() async {
    setState(() => _isSavingSettings = true);
    try {
      await _api.updateArtisanVisitSettings(widget.accessToken, widget.listingId, {
        'visit_mode': _visitMode,
        'opening_days': _openingDays.isEmpty ? null : _openingDays,
        'opening_time': _openTimeCtrl.text.trim().isEmpty ? null : _openTimeCtrl.text.trim(),
        'closing_time': _closeTimeCtrl.text.trim().isEmpty ? null : _closeTimeCtrl.text.trim(),
        'visitor_instructions':
            _instructionsCtrl.text.trim().isEmpty ? null : _instructionsCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Visit settings saved.')),
      );
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _isSavingSettings = false);
    }
  }

  Future<void> _addSlot() async {
    if (_slotDateCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter slot date (YYYY-MM-DD).')),
      );
      return;
    }
    setState(() => _isSavingSlot = true);
    try {
      await _api.createArtisanSlot(widget.accessToken, widget.listingId, {
        'slot_date': _slotDateCtrl.text.trim(),
        'start_time': _slotStartCtrl.text.trim(),
        'end_time': _slotEndCtrl.text.trim(),
        'max_visitors': int.tryParse(_slotMaxCtrl.text.trim()) ?? 5,
        'is_open': true,
      });
      if (!mounted) return;
      setState(() => _showAddSlotForm = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appointment slot added.')),
      );
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _isSavingSlot = false);
    }
  }

  Future<void> _editSlotCapacity(Map<String, dynamic> slot) async {
    final ctrl = TextEditingController(text: '${slot['max_visitors']}');
    final newMax = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Max Visitors'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Maximum Visitors',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newMax == null || newMax < 1) return;
    try {
      await _api.updateArtisanSlot(
        widget.accessToken,
        widget.listingId,
        slot['id'] as int,
        {'max_visitors': newMax},
      );
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  String _generateUuidV4() {
    final rng = Random.secure();
    String hex(int count) =>
        List.generate(count, (_) => rng.nextInt(16).toRadixString(16)).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-8${hex(3)}-${hex(12)}';
  }

  Future<void> _confirmAndPaySubscription() async {
    final sub = _subscription;
    if (sub == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Listing Subscription'),
        content: Text(
          'Deduct LKR ${sub['listing_fee_lkr']} from your Provider Wallet (Current: LKR ${sub['wallet_balance']}) for 30 days of Artisan listing publication?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0066FF),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm & Pay LKR 500'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _isPaying = true);
    try {
      final res = await _api.payArtisanSubscription(
        widget.accessToken,
        widget.listingId,
        confirmPayment: true,
        requestKey: _generateUuidV4(),
      );
      if (!mounted) return;
      setState(() => _subscription = res);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing subscription activated / renewed for 30 days!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _isPaying = false);
    }
  }

  Widget _buildVisitModeCard({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _visitMode == value;
    return InkWell(
      onTap: () => setState(() => _visitMode = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF0066FF) : const Color(0xFFE2E8F0),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF0066FF) : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 20,
                color: selected ? Colors.white : AppTheme.primaryNavy,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: Color(0xFF0066FF), size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = _subscription;
    final completed = (sub?['trial_appointments_completed'] as num?)?.toInt() ?? 0;
    final limit = (sub?['trial_appointments_limit'] as num?)?.toInt() ?? 3;
    final progress = limit > 0 ? (completed / limit).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(widget.listingTitle),
        backgroundColor: AppTheme.primaryNavy,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _loadAll, child: const Text('Retry')),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Visit Settings & Opening Hours',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildVisitModeCard(
                            value: 'appointment',
                            title: 'Appointment Based',
                            subtitle: 'Travelers book scheduled time slots in advance.',
                            icon: Icons.event_available,
                          ),
                          _buildVisitModeCard(
                            value: 'walk_in',
                            title: 'Walk-in Available',
                            subtitle: 'Travelers visit directly during opening hours.',
                            icon: Icons.storefront,
                          ),
                          _buildVisitModeCard(
                            value: 'both',
                            title: 'Appointment & Walk-in',
                            subtitle: 'Support both booked slots and walk-in visits.',
                            icon: Icons.groups,
                          ),
                          if (_visitMode == 'walk_in' || _visitMode == 'both') ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Opening Days',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryNavy),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: _weekdays.map((day) {
                                final selected = _openingDays.contains(day);
                                return FilterChip(
                                  label: Text(day),
                                  selected: selected,
                                  selectedColor: const Color(0xFF0066FF),
                                  labelStyle: TextStyle(
                                    color: selected ? Colors.white : AppTheme.primaryNavy,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  onSelected: (on) {
                                    setState(() {
                                      if (on) {
                                        _openingDays.add(day);
                                      } else {
                                        _openingDays.remove(day);
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _openTimeCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Opening Time (HH:MM)',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _closeTimeCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Closing Time (HH:MM)',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          TextField(
                            controller: _instructionsCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Visitor Instructions (Optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0066FF),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onPressed: _isSavingSettings ? null : _saveVisitSettings,
                              child: Text(_isSavingSettings ? 'Saving...' : 'Save Visit Settings'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_visitMode == 'appointment' || _visitMode == 'both') ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Appointment Availability',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.primaryNavy),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => setState(() => _showAddSlotForm = !_showAddSlotForm),
                                  icon: Icon(_showAddSlotForm ? Icons.close : Icons.add, size: 18),
                                  label: Text(_showAddSlotForm ? 'Cancel' : 'Add Slot'),
                                ),
                              ],
                            ),
                            if (_showAddSlotForm) ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: _slotDateCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Date (YYYY-MM-DD)',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _slotStartCtrl,
                                      decoration: const InputDecoration(labelText: 'Start (HH:MM)', border: OutlineInputBorder()),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _slotEndCtrl,
                                      decoration: const InputDecoration(labelText: 'End (HH:MM)', border: OutlineInputBorder()),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _slotMaxCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(labelText: 'Max Visitors', border: OutlineInputBorder()),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton(
                                onPressed: _isSavingSlot ? null : _addSlot,
                                child: Text(_isSavingSlot ? 'Adding...' : 'Save Appointment Slot'),
                              ),
                            ],
                            const SizedBox(height: 10),
                            if (_slots.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFCBD5E1)),
                                ),
                                child: const Text(
                                  'No appointment slots configured yet. Tap Add Slot to create availability.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                                ),
                              )
                            else
                              ..._slots.map((s) {
                                final isOpen = s['is_open'] == true;
                                final hasBookings = s['has_bookings'] == true;
                                return Card(
                                  elevation: 0,
                                  color: const Color(0xFFF8FBFF),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: const BorderSide(color: Color(0xFFDBEAFE)),
                                  ),
                                  child: ListTile(
                                    title: Text('${s['slot_date']} · ${s['start_time']} - ${s['end_time']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                    subtitle: Text('Booked ${s['booked_visitors']}/${s['max_visitors']} · ${isOpen ? 'Available' : 'Disabled'}'),
                                    trailing: Wrap(
                                      spacing: 4,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined, size: 20),
                                          onPressed: () => _editSlotCapacity(s),
                                        ),
                                        TextButton(
                                          onPressed: () async {
                                            await _api.updateArtisanSlot(widget.accessToken, widget.listingId, s['id'] as int, {'is_open': !isOpen});
                                            await _loadAll();
                                          },
                                          child: Text(isOpen ? 'Disable' : 'Enable'),
                                        ),
                                        if (!hasBookings)
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                                            onPressed: () async {
                                              await _api.deleteArtisanSlot(widget.accessToken, widget.listingId, s['id'] as int);
                                              await _loadAll();
                                            },
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                    ],
                    if (sub != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Listing Subscription & Free Trial',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.primaryNavy),
                            ),
                            const SizedBox(height: 8),
                            if (_visitMode == 'appointment' || _visitMode == 'both') ...[
                              Text('Free Completed Appointments: $completed / $limit', style: const TextStyle(fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              LinearProgressIndicator(value: progress, color: const Color(0xFF0066FF), backgroundColor: const Color(0xFFE2E8F0)),
                              const SizedBox(height: 10),
                            ],
                            if (sub['trial_expires_at'] != null)
                              Text('Trial Expiry: ${sub['trial_expires_at']}'),
                            Text('Subscription Status: ${sub['subscription_status']}'),
                            if (sub['subscription_expires_at'] != null)
                              Text('Subscription Expiry: ${sub['subscription_expires_at']}'),
                            const SizedBox(height: 6),
                            Text(
                              'Wallet Balance: LKR ${sub['wallet_balance']} · Fee: LKR ${sub['listing_fee_lkr']} / 30 days',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryNavy),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0066FF),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: _isPaying ? null : _confirmAndPaySubscription,
                                child: Text(
                                  _isPaying
                                      ? 'Processing...'
                                      : (sub['subscription_status'] == 'active'
                                          ? 'Renew Subscription (LKR 500)'
                                          : 'Activate Subscription (LKR 500)'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
    );
  }
}
