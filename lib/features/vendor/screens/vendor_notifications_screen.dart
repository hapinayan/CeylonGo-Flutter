import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/provider_profile_model.dart';
import '../models/vendor_models.dart';
import '../services/provider_api_service.dart';
import '../services/vendor_demo_service.dart';

/// Vendor Notifications Screen.
/// Uses `GET /api/v1/providers/me/notifications`, `PATCH .../read`, and
/// `POST .../read-all` when a real provider JWT is active; preserves
/// `VendorDemoService` in Demo Mode.
class VendorNotificationsScreen extends StatefulWidget {
  final ProviderApiService? providerService;
  final SecureStorageService? storageService;

  const VendorNotificationsScreen({
    super.key,
    this.providerService,
    this.storageService,
  });

  @override
  State<VendorNotificationsScreen> createState() =>
      _VendorNotificationsScreenState();
}

class _VendorNotificationsScreenState extends State<VendorNotificationsScreen> {
  final VendorDemoService _service = VendorDemoService.instance;
  late final ProviderApiService _apiService;
  late final SecureStorageService _storageService;

  bool _unreadOnly = false;
  bool _useRealApi = false;
  bool _isLoading = false;
  String? _accessToken;
  String? _errorMessage;
  List<ProviderNotificationItemModel> _apiItems = const [];
  int _apiUnreadCount = 0;

  @override
  void initState() {
    super.initState();
    _apiService = widget.providerService ?? ProviderApiService();
    _storageService = widget.storageService ?? SecureStorageService();
    _initSession();
  }

  Future<void> _initSession() async {
    String? token;
    try {
      token = await _storageService.getToken();
    } catch (_) {}
    if (!mounted) return;
    if (token != null &&
        token.trim().isNotEmpty &&
        !token.trim().startsWith('demo-')) {
      setState(() {
        _useRealApi = true;
        _accessToken = token!.trim();
      });
      await _loadRealNotifications();
    }
  }

  Future<void> _loadRealNotifications() async {
    final token = _accessToken;
    if (!_useRealApi || token == null) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final res = await _apiService.getNotifications(
        token,
        unreadOnly: _unreadOnly,
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _apiItems = res.items;
        _apiUnreadCount = res.unreadCount;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load notifications right now.';
      });
    }
  }

  Future<void> _handleUnauthorized() async {
    try {
      if (!await _storageService.clearIfTokenMatches(_accessToken)) return;
    } on SecureStorageException catch (_) {}
    VendorDemoService.instance.signOutVendor();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/vendor/login',
      (route) => false,
    );
  }

  Future<void> _markRealRead(ProviderNotificationItemModel item) async {
    final token = _accessToken;
    if (token == null || item.isRead) return;
    try {
      await _apiService.markNotificationRead(token, item.id);
      if (!mounted) return;
      setState(() {
        _apiItems = _apiItems
            .map((n) => n.id == item.id ? n.copyWith(isRead: true) : n)
            .toList();
        if (_unreadOnly) {
          _apiItems = _apiItems.where((n) => !n.isRead).toList();
        }
        if (_apiUnreadCount > 0) _apiUnreadCount--;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _markAllRealRead() async {
    final token = _accessToken;
    if (token == null) return;
    try {
      await _apiService.markAllNotificationsRead(token);
      if (!mounted) return;
      await _loadRealNotifications();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _openDetails(VendorNotificationItem item) {
    if (!item.isRead) {
      _service.markNotificationRead(item.id);
      setState(() {});
    }
    _showDetailSheet(item.type.label, item.title, item.message, item.timeLabel);
  }

  void _openApiDetails(ProviderNotificationItemModel item) {
    if (!item.isRead) {
      _markRealRead(item);
    }
    _showDetailSheet(
      item.notificationType.toUpperCase(),
      item.title,
      item.message,
      item.createdAt != null
          ? '${item.createdAt!.year}-${item.createdAt!.month.toString().padLeft(2, '0')}-${item.createdAt!.day.toString().padLeft(2, '0')}'
          : 'Recent',
    );
  }

  void _showDetailSheet(
    String typeLabel,
    String title,
    String message,
    String timeLabel,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                typeLabel,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0A4DF5),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primaryNavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                timeLabel,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A4DF5),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final demoAll = _service.notifications;
    final demoItems =
        _unreadOnly ? demoAll.where((n) => !n.isRead).toList() : demoAll;
    final unreadCount = _useRealApi
        ? _apiUnreadCount
        : demoAll.where((n) => !n.isRead).length;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Notifications',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryNavy,
          ),
        ),
        actions: [
          if (unreadCount > 0)
            TextButton(
              key: const Key('mark_all_notifications_read_btn'),
              onPressed: () {
                if (_useRealApi) {
                  _markAllRealRead();
                } else {
                  _service.markAllNotificationsRead();
                  setState(() {});
                }
              },
              child: const Text(
                'Mark all read',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0A4DF5),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  ChoiceChip(
                    key: const Key('notifications_filter_all'),
                    label: const Text('All'),
                    selected: !_unreadOnly,
                    selectedColor: const Color(0xFF0A4DF5),
                    backgroundColor: const Color(0xFFF8FAFC),
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: !_unreadOnly ? Colors.white : AppTheme.primaryNavy,
                    ),
                    onSelected: (_) {
                      setState(() => _unreadOnly = false);
                      if (_useRealApi) _loadRealNotifications();
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    key: const Key('notifications_filter_unread'),
                    label: Text('Unread ($unreadCount)'),
                    selected: _unreadOnly,
                    selectedColor: const Color(0xFF0A4DF5),
                    backgroundColor: const Color(0xFFF8FAFC),
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _unreadOnly ? Colors.white : AppTheme.primaryNavy,
                    ),
                    onSelected: (_) {
                      setState(() => _unreadOnly = true);
                      if (_useRealApi) _loadRealNotifications();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: _useRealApi
                  ? (_isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.primaryNavy,
                          ),
                        )
                      : _errorMessage != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _errorMessage!,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 12),
                                    ElevatedButton(
                                      key: const Key('vendor_notif_retry_btn'),
                                      onPressed: _loadRealNotifications,
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _apiItems.isEmpty
                              ? const Center(
                                  key: Key('notifications_empty_state'),
                                  child: Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Text(
                                      'No notifications to show.',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 14,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                  itemCount: _apiItems.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    final item = _apiItems[index];
                                    return _buildNotificationCard(
                                      id: '${item.id}',
                                      title: item.title,
                                      message: item.message,
                                      timeLabel: item.createdAt != null
                                          ? '${item.createdAt!.year}-${item.createdAt!.month.toString().padLeft(2, '0')}-${item.createdAt!.day.toString().padLeft(2, '0')}'
                                          : 'Recent',
                                      isRead: item.isRead,
                                      onTap: () => _openApiDetails(item),
                                      onMarkRead: () => _markRealRead(item),
                                    );
                                  },
                                ))
                  : demoItems.isEmpty
                      ? const Center(
                          key: Key('notifications_empty_state'),
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No notifications to show.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: demoItems.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = demoItems[index];
                            return _buildNotificationCard(
                              id: item.id,
                              title: item.title,
                              message: item.message,
                              timeLabel: item.timeLabel,
                              isRead: item.isRead,
                              onTap: () => _openDetails(item),
                              onMarkRead: () {
                                _service.markNotificationRead(item.id);
                                setState(() {});
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard({
    required String id,
    required String title,
    required String message,
    required String timeLabel,
    required bool isRead,
    required VoidCallback onTap,
    required VoidCallback onMarkRead,
  }) {
    return InkWell(
      key: Key('notification_item_$id'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isRead ? Colors.white : const Color(0xFFF0F6FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isRead ? const Color(0xFFE2E8F0) : const Color(0xFFBFDBFE),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isRead
                  ? Icons.notifications_none_rounded
                  : Icons.notifications_active_rounded,
              color: isRead ? const Color(0xFF64748B) : const Color(0xFF0A4DF5),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight:
                                isRead ? FontWeight.w600 : FontWeight.w700,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                      ),
                      if (!isRead)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF0A4DF5),
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        timeLabel,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      if (!isRead)
                        InkWell(
                          key: Key('mark_read_$id'),
                          onTap: onMarkRead,
                          child: const Text(
                            'Mark as Read',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0A4DF5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
