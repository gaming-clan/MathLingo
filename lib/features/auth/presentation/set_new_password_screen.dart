import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../../responsive.dart';
import '../../../shared/widgets/cosmic_button.dart';
import '../../../shared/widgets/cosmic_top_bar.dart';
import '../../../shared/widgets/glass_panel.dart';
import '../providers/auth_provider.dart';
import '../services/auth_service.dart';

/// Ekrani "Vendos fjalëkalim të ri".
///
/// Hapet nga PasswordRecoveryLinkHandler pas ngjarjes
/// `AuthChangeEvent.passwordRecovery` (lidhja nga email-i i rivendosjes).
class SetNewPasswordScreen extends ConsumerStatefulWidget {
  const SetNewPasswordScreen({super.key});

  @override
  ConsumerState<SetNewPasswordScreen> createState() =>
      _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends ConsumerState<SetNewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await ref
        .read(authProvider.notifier)
        .completePasswordRecovery(_passwordCtrl.text);
  }

  void _showSnack(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
        backgroundColor: isError
            ? CosmicColors.error
            : CosmicColors.primaryContainer,
      ),
    );
  }

  String _localizeError(AppLocalizations l10n, String key) => switch (key) {
    'authErrorWeakPassword' => l10n.authErrorWeakPassword,
    'authErrorSamePassword' => l10n.authErrorSamePassword,
    'authResetLinkInvalid' => l10n.authResetLinkInvalid,
    'authErrorTooManyRequests' => l10n.authErrorTooManyRequests,
    'authErrorNetwork' => l10n.authErrorNetwork,
    'authErrorCloudNotReady' => l10n.authErrorCloudNotReady,
    'authErrorUserDisabled' => l10n.authErrorUserDisabled,
    _ => l10n.authErrorUnknown,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isLoading = ref.watch(authProvider) is AuthStateLoading;

    ref.listen<AuthState>(authProvider, (prev, next) {
      if (!mounted || prev is! AuthStateLoading) return;
      if (next is AuthStateAuthenticated) {
        _showSnack(l10n.authNewPasswordSuccess, isError: false);
        Navigator.of(context).maybePop();
      } else if (next is AuthStateError) {
        _showSnack(_localizeError(l10n, next.messageKey), isError: true);
        ref.read(authProvider.notifier).clearError();
      }
    });

    return Scaffold(
      backgroundColor: CosmicColors.background,
      appBar: const CosmicTopBar(showBackButton: true),
      body: ResponsivePage(
        maxWidth: 480,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.authNewPasswordTitle,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: CosmicColors.primaryContainer,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.authNewPasswordSubtitle,
                style: TextStyle(
                  color: CosmicColors.onSurfaceVariant,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 28),
              GlassPanel(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    TextFormField(
                      key: const Key('newPasswordField'),
                      controller: _passwordCtrl,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      style: const TextStyle(color: CosmicColors.onSurface),
                      decoration: _inputDecoration(
                        label: l10n.authNewPasswordLabel,
                        hint: l10n.authPasswordHint,
                        obscured: _obscurePassword,
                        onToggle: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                      validator: (v) => AuthService.isValidPassword(v ?? '')
                          ? null
                          : l10n.authErrorWeakPassword,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('confirmPasswordField'),
                      controller: _confirmCtrl,
                      obscureText: _obscureConfirm,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _onSave(),
                      style: const TextStyle(color: CosmicColors.onSurface),
                      decoration: _inputDecoration(
                        label: l10n.authConfirmPasswordLabel,
                        hint: l10n.authConfirmPasswordHint,
                        obscured: _obscureConfirm,
                        onToggle: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                      validator: (v) => v == _passwordCtrl.text
                          ? null
                          : l10n.authErrorPasswordMismatch,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              CosmicButton(
                label: isLoading
                    ? l10n.authNewPasswordSaving
                    : l10n.authNewPasswordSave,
                icon: isLoading ? null : Icons.lock_reset_outlined,
                onPressed: isLoading ? null : _onSave,
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required bool obscured,
    required VoidCallback onToggle,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: const Icon(
        Icons.lock_outline,
        color: CosmicColors.onSurfaceVariant,
        size: 20,
      ),
      suffixIcon: IconButton(
        icon: Icon(
          obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: CosmicColors.onSurfaceVariant,
          size: 20,
        ),
        onPressed: onToggle,
      ),
      labelStyle: const TextStyle(color: CosmicColors.onSurfaceVariant),
      hintStyle: const TextStyle(
        color: CosmicColors.onSurfaceVariant,
        fontSize: 13,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CosmicColors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: CosmicColors.primaryContainer,
          width: 2,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CosmicColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CosmicColors.error, width: 2),
      ),
      filled: true,
      fillColor: CosmicColors.surface.withValues(alpha: 0.5),
    );
  }
}
