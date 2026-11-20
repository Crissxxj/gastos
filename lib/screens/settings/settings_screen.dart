import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../providers/auth_providers.dart';
import '../../providers/lock_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/account_deletion_service.dart';

/// Pantalla de Ajustes: moneda, tema, seguridad, exportación a CSV, borrado
/// de datos y sesión (§7.7).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _symbolController = TextEditingController();
  bool _exporting = false;
  bool _checkingLock = false;
  bool _deletingAccount = false;

  @override
  void dispose() {
    _symbolController.dispose();
    super.dispose();
  }

  /// Guarda unos ajustes nuevos.
  Future<void> _save(AppSettings settings) async {
    await ref.read(settingsProvider.notifier).save(settings);
  }

  /// Exporta el histórico a CSV y abre la hoja de compartir (§7.7).
  Future<void> _exportCsv() async {
    setState(() => _exporting = true);

    try {
      final file = await ref.read(csvExportServiceProvider).export();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Gastos',
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar el CSV: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// Borra todos los datos, con doble confirmación (§7.7).
  Future<void> _deleteAllData() async {
    final first = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Borrar todos los datos?'),
        content: const Text(
          'Se borrarán todos los movimientos y presupuestos, y las categorías '
          'vuelven a las de por defecto. Los ajustes se conservan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );

    if (first != true || !mounted) return;

    final second = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Seguro?'),
        content: const Text(
          'Esta acción no se puede deshacer. ¿Quieres borrar todos los datos?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Borrar todo'),
          ),
        ],
      ),
    );

    if (second != true || !mounted) return;

    try {
      await ref.read(dataResetServiceProvider).reset();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudieron borrar los datos: $error')),
        );
      }
      return;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Se borraron todos los datos')),
      );
    }
  }

  /// Activa o desactiva el bloqueo con huella/PIN (Fase 9).
  Future<void> _toggleLock(bool enabled) async {
    if (enabled) {
      setState(() => _checkingLock = true);
      final available = await canUseDeviceLock();
      if (!mounted) return;
      setState(() => _checkingLock = false);

      if (!available) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tu teléfono no tiene huella, rostro ni bloqueo de pantalla '
              'configurado. Actívalo primero en los ajustes del teléfono.',
            ),
          ),
        );
        return;
      }
    }

    await ref.read(settingsProvider.notifier).setAppLockEnabled(enabled);
  }

  /// Cierra la sesión de la cuenta (Fase 9).
  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Tus datos quedan guardados en tu cuenta y los verás de nuevo '
          'cuando entres. Tendrás que iniciar sesión otra vez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(authServiceProvider).signOut();
      // El router reacciona al cambio de sesión y lleva a /login.
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo cerrar la sesión: $error')),
        );
      }
    }
  }

  /// Abre un enlace en el navegador.
  Future<void> _openLink(String url) async {
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el enlace')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir el enlace: $error')),
        );
      }
    }
  }

  /// Elimina la cuenta y todos sus datos (requisito de Play Store).
  Future<void> _deleteAccount() async {
    final deleter = ref.read(accountDeletionServiceProvider);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar tu cuenta?'),
        content: const Text(
          'Se borrarán para siempre tu cuenta y todos tus datos: '
          'movimientos, categorías, presupuestos y deudas.\n\n'
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    String? password;
    if (deleter.needsPassword) {
      // En cuentas de correo hay que confirmar la contraseña: Firebase exige
      // un inicio de sesión reciente para borrar la cuenta.
      password = await showDialog<String>(
        context: context,
        builder: (_) => const _PasswordConfirmDialog(),
      );
      if (password == null || !mounted) return;
    } else {
      final verified = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Verifica con Google'),
          content: const Text(
            'Para borrar la cuenta necesitamos comprobar que eres tú. '
            'Se abrirá el diálogo de Google; no se borrará nada si cancelas.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
              ),
              child: const Text('Eliminar cuenta'),
            ),
          ],
        ),
      );
      if (verified != true || !mounted) return;
    }

    setState(() => _deletingAccount = true);

    try {
      await deleter.deleteAccount(password: password);
      // El router detecta que ya no hay sesión y lleva a /login.
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(accountDeletionErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);

    // El campo del símbolo refleja los ajustes cargados.
    if (_symbolController.text.isEmpty && settings.currencySymbol.isNotEmpty) {
      _symbolController.text = settings.currencySymbol;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _SectionTitle('Moneda'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _symbolController,
              maxLength: 4,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                labelText: 'Símbolo',
                hintText: r'$',
                counterText: '',
              ),
              onChanged: (value) => _save(
                settings.copyWith(currencySymbol: value),
              ),
            ),
          ),
          ListTile(
            title: const Text('Decimales'),
            subtitle: Text(
              settings.decimalDigits == 0
                  ? 'Sin decimales'
                  : '${settings.decimalDigits} decimales',
            ),
            trailing: DropdownButton<int>(
              value: settings.decimalDigits,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 0, child: Text('0')),
                DropdownMenuItem(value: 1, child: Text('1')),
                DropdownMenuItem(value: 2, child: Text('2')),
              ],
              onChanged: (value) {
                if (value == null) return;
                _save(settings.copyWith(decimalDigits: value));
              },
            ),
          ),
          ListTile(
            title: const Text('Posición del símbolo'),
            subtitle: Text(
              settings.symbolAfter ? 'Después del importe' : 'Antes del importe',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Antes')),
                ButtonSegment(value: true, label: Text('Después')),
              ],
              selected: {settings.symbolAfter},
              onSelectionChanged: (selection) =>
                  _save(settings.copyWith(symbolAfter: selection.first)),
            ),
          ),
          const Divider(height: 32),
          _SectionTitle('Apariencia'),
          RadioGroup<ThemeMode>(
            groupValue: settings.themeMode,
            onChanged: (value) {
              if (value != null) {
                _save(settings.copyWith(themeMode: value));
              }
            },
            child: Column(
              children: [
                for (final mode in ThemeMode.values)
                  RadioListTile<ThemeMode>(
                    value: mode,
                    title: Text(_themeLabel(mode)),
                  ),
              ],
            ),
          ),
          const Divider(height: 32),
          _SectionTitle('Seguridad'),
          ListTile(
            leading: const Icon(Icons.fingerprint),
            title: const Text('Bloqueo con huella o PIN'),
            subtitle: const Text(
              'Pide tu huella, rostro o PIN del teléfono al abrir la app',
            ),
            trailing: _checkingLock
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Switch(
                    value: settings.appLockEnabled,
                    onChanged: _toggleLock,
                  ),
          ),
          const Divider(height: 32),
          _SectionTitle('Cuenta'),
          ListTile(
            leading: const Icon(Icons.account_circle),
            title: const Text('Cerrar sesión'),
            subtitle: const Text('Tus datos quedan guardados en tu cuenta'),
            onTap: _deletingAccount ? null : _signOut,
          ),
          ListTile(
            leading: Icon(
              Icons.person_remove,
              color: theme.colorScheme.error,
            ),
            title: Text(
              'Eliminar cuenta',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            subtitle: const Text(
              'Borra tu cuenta y todos tus datos para siempre',
            ),
            trailing: _deletingAccount
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: _deletingAccount ? null : _deleteAccount,
          ),
          const Divider(height: 32),
          _SectionTitle('Datos'),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: const Text('Exportar a CSV'),
            subtitle: const Text('Comparte todos los movimientos en un archivo'),
            trailing: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right),
            onTap: _exporting ? null : _exportCsv,
          ),
          ListTile(
            leading: Icon(
              Icons.delete_forever,
              color: theme.colorScheme.error,
            ),
            title: Text(
              'Borrar todos los datos',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            subtitle: const Text('Movimientos, presupuestos y categorías'),
            onTap: _deleteAllData,
          ),
          const Divider(height: 32),
          _SectionTitle('Acerca de'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text(AppConstants.appName),
            subtitle: Text('Versión ${AppConstants.appVersion}'),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Política de privacidad'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => _openLink(AppConstants.privacyPolicyUrl),
          ),
        ],
      ),
    );
  }

  /// Nombre legible de un modo de tema.
  static String _themeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'Claro',
      ThemeMode.dark => 'Oscuro',
      ThemeMode.system => 'Del sistema',
    };
  }
}

/// Diálogo que pide la contraseña antes de borrar la cuenta.
///
/// Devuelve la contraseña escrita, o `null` si el usuario cancela.
class _PasswordConfirmDialog extends StatefulWidget {
  const _PasswordConfirmDialog();

  @override
  State<_PasswordConfirmDialog> createState() => _PasswordConfirmDialogState();
}

class _PasswordConfirmDialogState extends State<_PasswordConfirmDialog> {
  final _controller = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Escribe tu contraseña');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Confirma tu contraseña'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Para borrar la cuenta necesitamos comprobar que eres tú.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Contraseña',
              errorText: _error,
              suffixIcon: IconButton(
                tooltip: _obscure
                    ? 'Mostrar contraseña'
                    : 'Ocultar contraseña',
                icon: Icon(
                  _obscure ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
          ),
          child: const Text('Eliminar cuenta'),
        ),
      ],
    );
  }
}

/// Título de una sección de ajustes.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
