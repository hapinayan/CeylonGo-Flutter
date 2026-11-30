import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/models/user_model.dart';
import '../../auth/services/auth_service.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/traveler_profile_photo_models.dart';
import '../services/traveler_profile_photo_picker.dart';
import '../services/traveler_profile_photo_storage.dart';
import '../widgets/traveler_photo_editor_sheet.dart';

/// Traveler Profile Details & Edit Screen.
/// Fetches verified user details from `GET /api/v1/auth/me` and accurately
/// discloses that server-side Traveler profile updates are not yet supported
/// by the CeylonGo backend (never fabricates a server save).
class TravelerProfileDetailsScreen extends StatefulWidget {
  final UserModel? initialUser;
  final AuthService? authService;
  final SecureStorageService? storageService;
  final TravelerProfilePhotoStore? photoStore;
  final TravelerProfilePhotoPicker? photoPicker;

  const TravelerProfileDetailsScreen({
    super.key,
    this.initialUser,
    this.authService,
    this.storageService,
    this.photoStore,
    this.photoPicker,
  });

  @override
  State<TravelerProfileDetailsScreen> createState() =>
      _TravelerProfileDetailsScreenState();
}

class _TravelerProfileDetailsScreenState
    extends State<TravelerProfileDetailsScreen> {
  late final AuthService _authService;
  late final SecureStorageService _storageService;
  late final TravelerProfilePhotoStore _photoStore;
  late final TravelerProfilePhotoPicker _photoPicker;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  UserModel? _user;
  TravelerProfilePhotoData? _photo;
  bool _isLoading = true;
  bool _isGuest = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _storageService = widget.storageService ?? SecureStorageService();
    _photoStore = widget.photoStore ?? FileTravelerProfilePhotoStore();
    _photoPicker = widget.photoPicker ?? TravelerProfilePhotoPicker();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String get _accountKey {
    final u = _user;
    if (u == null || u.role == 'provider') return '';
    if (u.id.trim().isNotEmpty) return u.id.trim();
    if (u.email.trim().isNotEmpty) return u.email.trim().toLowerCase();
    return '';
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    if (widget.initialUser != null) {
      _applyUser(widget.initialUser!);
      await _loadPhoto();
      return;
    }

    try {
      final token = await _storageService.getToken();
      final cached = await _storageService.getUser();

      if (token != null &&
          token.trim().isNotEmpty &&
          !token.trim().startsWith('demo-')) {
        try {
          final fresh = await _authService.getMe(token.trim());
          await _storageService.saveUser(fresh);
          if (!mounted) return;
          _applyUser(fresh);
          await _loadPhoto();
          return;
        } on ApiError catch (e) {
          if (e.statusCode == 401) {
            await _storageService.clear();
            if (!mounted) return;
            setState(() {
              _user = null;
              _isGuest = true;
              _isLoading = false;
              _errorMessage = 'Your session expired. Please sign in again.';
            });
            return;
          }
          if (cached != null) {
            if (!mounted) return;
            _applyUser(cached);
            setState(() => _errorMessage = e.message);
            await _loadPhoto();
            return;
          }
          if (!mounted) return;
          setState(() {
            _isLoading = false;
            _errorMessage = e.message;
          });
          return;
        }
      }

      if (cached != null) {
        if (!mounted) return;
        _applyUser(cached);
        await _loadPhoto();
        return;
      }

      if (!mounted) return;
      setState(() {
        _user = null;
        _isGuest = true;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load profile details right now.';
      });
    }
  }

  void _applyUser(UserModel user) {
    _user = user;
    _isGuest = false;
    _isLoading = false;
    _nameController.text = user.fullName;
    _emailController.text = user.email;
    if (mounted) setState(() {});
  }

  Future<void> _loadPhoto() async {
    final key = _accountKey;
    if (key.isEmpty) return;
    final loaded = await _photoStore.loadForAccount(key);
    if (!mounted || key != _accountKey) return;
    setState(() => _photo = loaded);
  }

  Future<void> _promptLogin() async {
    final authed = await TravelerAuthGate.requireLogin(
      context,
      actionDescription: 'view and manage your Traveler profile',
      storageService: _storageService,
    );
    if (authed && mounted) {
      await _loadProfile();
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'TR';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  void _openLocalPhotoSheet() {
    final key = _accountKey;
    final user = _user;
    if (key.isEmpty || user == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TravelerPhotoEditorSheet(
        accountKey: key,
        initials: _initials(user.fullName),
        currentPhoto: _photo,
        photoStore: _photoStore,
        photoPicker: _photoPicker,
        onPhotoChanged: (updated) {
          if (!mounted) return;
          setState(() => _photo = updated);
        },
      ),
    );
  }

  void _onValidateFormOnly() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Profile editing is not yet supported by the CeylonGo backend API.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Personal Details',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
        actions: [
          if (!_isGuest && !_isLoading)
            IconButton(
              key: const Key('profile_details_refresh_btn'),
              tooltip: 'Refresh from server',
              onPressed: _loadProfile,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryNavy),
            )
          : _isGuest
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 48,
                          color: AppTheme.primaryNavy,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage ??
                              'Sign in as a Traveler to view your personal details.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          key: const Key('profile_details_signin_btn'),
                          onPressed: _promptLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryNavy,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Sign In as Traveler'),
                        ),
                      ],
                    ),
                  ),
                )
              : _user == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _errorMessage ??
                                  'Could not load your profile details.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              key: const Key('profile_details_retry_btn'),
                              onPressed: _loadProfile,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 38,
                                    backgroundColor: const Color(0xFFEEF4FF),
                                    backgroundImage: _photo != null
                                        ? MemoryImage(_photo!.bytes)
                                        : null,
                                    child: _photo == null
                                        ? Text(
                                            _initials(_user!.fullName),
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 22,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.primaryNavy,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    key: const Key('profile_details_avatar_btn'),
                                    onPressed: _openLocalPhotoSheet,
                                    icon: const Icon(
                                      Icons.photo_camera_outlined,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Change Device Avatar (Local Only)',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              key: const Key('profile_edit_backend_notice'),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.primarySubtle,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppTheme.primaryNavy.withAlpha(50),
                                ),
                              ),
                              child: const Text(
                                'Account details are synced from GET /api/v1/auth/me. Server-side profile editing is not yet supported by the CeylonGo backend API, so changes here cannot be saved to your account.',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            if (_errorMessage != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  color: AppTheme.errorRed,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const Key('profile_edit_name_field'),
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Full Name',
                                border: OutlineInputBorder(),
                              ),
                              validator: (val) {
                                final trimmed = val?.trim() ?? '';
                                if (trimmed.length < 2) {
                                  return 'Enter your full name (at least 2 characters).';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const Key('profile_edit_email_field'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                border: OutlineInputBorder(),
                              ),
                              validator: (val) {
                                final trimmed = val?.trim() ?? '';
                                final valid = RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                ).hasMatch(trimmed);
                                if (!valid) {
                                  return 'Enter a valid email address.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Account Role',
                                border: OutlineInputBorder(),
                              ),
                              child: Text(
                                _user!.role.toUpperCase(),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: OutlinedButton(
                                key: const Key('profile_edit_validate_btn'),
                                onPressed: _onValidateFormOnly,
                                child: const Text(
                                  'Server Profile Update Unavailable',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
    );
  }
}

