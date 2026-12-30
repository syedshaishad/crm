import 'package:material_ui/material_ui.dart';
import 'package:forui/forui.dart';

import '../core/session.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// Server + credential gate. The customer points the app at their own CRM
/// installation and signs in with the same account they use on the web.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _server = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _busy = false;
  bool _needsTwofa = false;
  bool _obscure = true;
  bool _prefilled = false;
  CoreError? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Prefill the last server the user signed in to (kept across sign-outs).
    if (!_prefilled) {
      _prefilled = true;
      final last = AppScope.read(context).lastServer;
      if (last != null && last.isNotEmpty) _server.text = last;
    }
  }

  @override
  void dispose() {
    _server.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    CoreError? err;
    try {
      err = await AppScope.read(context).signIn(
        serverUrl: _server.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        code: _code.text.trim(),
      );
    } catch (e) {
      // Never leave the button spinning on an unexpected failure.
      err = CoreError(kind: 'internal', message: 'Sign in failed: $e');
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
      _needsTwofa = err?.needsTwofa ?? false;
      if (_needsTwofa) _code.text = '';
    });
    if (err == null) {
      _password.clear();
      _code.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const BrandMark(),
                  const SizedBox(height: 28),
                  const Text('Sign in to your server', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
                  const SizedBox(height: 6),
                  Text(
                    'Use the address of your CRM installation and the same login you use on the web.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _server,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    onChanged: (_) => AppScope.read(context).forgetDetected(),
                    decoration: const InputDecoration(
                      labelText: 'Server address',
                      hintText: 'https://crm.example.com',
                      prefixIcon: Icon(Icons.dns_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your server address' : null,
                  ),
                  _ServerChips(
                    onPick: (url) {
                      AppScope.read(context).forgetDetected();
                      setState(() => _server.text = url);
                    },
                    onFillDemo: () {
                      final detected = AppScope.read(context).detectedServer;
                      setState(() {
                        _email.text = detected?.demoEmail ?? '';
                        _password.text = detected?.demoPassword ?? '';
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                    validator: (v) => (v == null || !v.contains('@')) ? 'Enter your email' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    // Never let the keyboard "help" with a password: no
                    // autocorrect, no suggestions, no auto-capitalization.
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.none,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                  ),
                  if (_needsTwofa) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Two-factor code',
                        hintText: '123456 or a recovery code',
                        prefixIcon: Icon(Icons.shield_outlined),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Theme.of(context).colorScheme.errorContainer, borderRadius: BorderRadius.circular(10)),
                      child: Row(children: [
                        Icon(Icons.error_outline, size: 18, color: Theme.of(context).colorScheme.onErrorContainer),
                        const SizedBox(width: 8),
                        Expanded(child: Text(coreErrorMessage(_error), style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer))),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FButton(
                    onPress: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                        : const Text('Sign in'),
                  ),
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.lock, size: 13, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(width: 5),
                    Flexible(child: Text('Your data stays on your server.', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5))),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Confirms the entered address answered the CRM handshake and offers the
/// recently used servers for one-tap switching.
class _ServerChips extends StatelessWidget {
  final ValueChanged<String> onPick;
  final VoidCallback? onFillDemo;

  const _ServerChips({required this.onPick, this.onFillDemo});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final detected = state.detectedServer;
    final recent = state.recentServers.take(4).toList();
    if (detected == null && recent.isEmpty) return const SizedBox(height: 14);

    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        if (detected != null)
          Chip(
            avatar: const Icon(Icons.check_circle, size: 16, color: Color(0xFF15803D)),
            label: Text('Connected to ${detected.name} v${detected.version}', style: TextStyle(color: scheme.onSurface)),
            visualDensity: VisualDensity.compact,
          ),
        if (detected?.demoEmail != null && onFillDemo != null)
          ActionChip(
            avatar: const Icon(Icons.science_outlined, size: 15),
            label: const Text('Demo account — tap to fill'),
            visualDensity: VisualDensity.compact,
            onPressed: onFillDemo,
          ),
        for (final s in recent)
          ActionChip(
            avatar: const Icon(Icons.dns_outlined, size: 15),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(s, overflow: TextOverflow.ellipsis),
            ),
            visualDensity: VisualDensity.compact,
            onPressed: () => onPick(s),
          ),
      ]),
    );
  }
}

/// First frame while the saved session is restored.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          BrandMark(),
          SizedBox(height: 22),
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
        ]),
      ),
    );
  }
}
