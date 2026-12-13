/// Proton engine pages (build 2193, mode 9) — Mozilla-shaped:
/// home status, country/server list with per-server ping,
/// account page with in-app sign-in (SRP + TOTP + captcha
/// WebView). English copy for the new engine (l10n follow-up);
/// no fake controls — every button here acts.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../proton/proton_client.dart';
import '../../proton/proton_controller.dart';
import '../widgets.dart' show CountryFlag;
import 'ember_theme.dart';
import 'map_widgets.dart';

/// Captcha WebView host allowlist (pure, regression-locked):
/// https on a Proton host only. The server-supplied WebUrl
/// is checked BEFORE the first load — the initial request
/// carries the x-pm-uid header, which must never ride to a
/// non-Proton host.
bool protonCaptchaHostAllowed(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return false;
  return uri.host == 'proton.me' || uri.host.endsWith('.proton.me');
}

Color protonPingColor(ProtonPingBand band) => switch (band) {
  ProtonPingBand.green => Ember.green,
  ProtonPingBand.yellow => Ember.amber,
  ProtonPingBand.red => Ember.red,
  ProtonPingBand.failed => Ember.red,
};

Widget _pingChip(ProtonController proton, ProtonPhysical physical) {
  if (proton.pinging.contains(physical.id)) {
    return const SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2, color: Ember.orange),
    );
  }
  final ms = proton.pings[physical.id];
  if (ms == null) return const SizedBox.shrink();
  final color = protonPingColor(protonPingBand(ms));
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color),
    ),
    child: Text(
      ms < 0 ? 'Failed' : '$ms ms',
      style: Ember.caption.copyWith(color: color, fontWeight: FontWeight.w600),
    ),
  );
}

class ProtonHomePage extends StatelessWidget {
  const ProtonHomePage({super.key, required this.proton});
  final ProtonController proton;

  @override
  Widget build(BuildContext context) {
    final on = proton.connected;
    final busy = proton.sessionConnecting;
    final error = proton.lastError ?? proton.storeError;
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        children: [
          SizedBox(height: emberHomeTopGap(constraints.maxHeight)),
          Text('Proton', style: Ember.hero),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: on
                      ? Ember.green
                      : busy
                      ? Ember.amber
                      : Ember.faint,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  on
                      ? 'Connected'
                      : busy
                      ? 'Connecting…'
                      : 'Not connected',
                  style: Ember.heading,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            !proton.signedIn
                ? 'Sign in with your Proton account to load the '
                      'free countries and servers.'
                : proton.connectedLabel.isNotEmpty
                ? 'Server: ${proton.connectedLabel}'
                : 'Pick a server in the Servers tab.',
            style: Ember.body,
          ),
          if (proton.signedIn && proton.username.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${proton.username}'
              '${proton.planName.isNotEmpty ? ' · ${proton.planName}' : ''}',
              style: Ember.caption,
            ),
          ],
          if (!proton.signedIn) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Ember.orange,
                  foregroundColor: Colors.black,
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProtonSignInPage(proton: proton),
                  ),
                ),
                child: const Text('Sign in to Proton'),
              ),
            ),
          ],
          if (error != null && !on) ...[
            const SizedBox(height: 12),
            MapGlass(
              blur: false,
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: Ember.red,
                  ),
                  const SizedBox(width: 7),
                  Expanded(child: SelectableText(error, style: Ember.body)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ProtonServersView extends StatefulWidget {
  const ProtonServersView({super.key, required this.proton});
  final ProtonController proton;

  @override
  State<ProtonServersView> createState() => _ProtonServersViewState();
}

class _ProtonServersViewState extends State<ProtonServersView> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    final proton = widget.proton;
    if (proton.signedIn && proton.logicals.isEmpty && !proton.serversLoading) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => proton.refreshAccountAndServers(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final proton = widget.proton;
    return ListenableBuilder(
      listenable: proton,
      builder: (context, _) {
        if (!proton.signedIn) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Text('Servers', style: Ember.hero),
              const SizedBox(height: 12),
              Text(
                'Sign in to your Proton account first — the free '
                'countries and servers load from your account.',
                style: Ember.body,
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Ember.orange,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ProtonSignInPage(proton: proton),
                    ),
                  ),
                  child: const Text('Sign in to Proton'),
                ),
              ),
            ],
          );
        }
        final q = _query.trim().toLowerCase();
        final logicals = proton.logicals.where((l) {
          if (q.isEmpty) return true;
          return l.name.toLowerCase().contains(q) ||
              l.city.toLowerCase().contains(q) ||
              l.exitCountry.toLowerCase().contains(q);
        }).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Row(
              children: [
                Expanded(child: Text('Servers', style: Ember.hero)),
                if (proton.serversLoading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Ember.orange,
                    ),
                  )
                else
                  IconButton(
                    tooltip: 'Refresh server list',
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: Ember.orange,
                    ),
                    onPressed: proton.refreshAccountAndServers,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              proton.maxTier <= 0
                  ? 'Free servers for your account. Tap a server to '
                        'select it, ping it, then connect from Home.'
                  : 'Servers for your plan (tier ${proton.maxTier}). '
                        'Tap to select, ping, then connect from Home.',
              style: Ember.caption,
            ),
            const SizedBox(height: 12),
            TextField(
              style: Ember.body,
              decoration: const InputDecoration(
                hintText: 'Search country or city',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            if (proton.serversError != null) ...[
              MapGlass(
                blur: false,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'The server list could not be loaded',
                      style: Ember.heading,
                    ),
                    const SizedBox(height: 6),
                    SelectableText(proton.serversError!, style: Ember.body),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: proton.refreshAccountAndServers,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (!proton.serversLoading && logicals.isEmpty)
              Text(
                proton.logicals.isEmpty
                    ? 'No servers returned for this account yet. '
                          'Refresh to try again.'
                    : 'No server matches the search.',
                style: Ember.body,
              ),
            for (final logical in logicals) ...[
              _LogicalCard(proton: proton, logical: logical),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

class _LogicalCard extends StatelessWidget {
  const _LogicalCard({required this.proton, required this.logical});
  final ProtonController proton;
  final ProtonLogical logical;

  @override
  Widget build(BuildContext context) {
    final online = [...logical.onlineServers]
      ..sort((a, b) => (a.load ?? 999).compareTo(b.load ?? 999));
    final best = online.first;
    final selected = proton.selectedLogicalId == logical.id;
    return MapGlass(
      blur: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CountryFlag(code: logical.exitCountry, width: 26),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => proton.selectServer(logical, best),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          if (logical.city.isNotEmpty) logical.city,
                          logical.exitCountry,
                        ].join(' · '),
                        style: Ember.heading,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${logical.name}'
                        '${logical.load != null ? ' · load ${logical.load}%' : ''}'
                        ' · ${online.length} server${online.length == 1 ? '' : 's'}',
                        style: Ember.caption,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              _pingChip(proton, best),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Ping this server',
                icon: const Icon(Icons.speed_rounded, color: Ember.orange),
                onPressed: proton.pinging.contains(best.id)
                    ? null
                    : () => proton.pingServer(logical, best),
              ),
              if (selected)
                const Icon(Icons.check_circle_rounded, color: Ember.orange),
            ],
          ),
          if (online.length > 1)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('All servers', style: Ember.caption),
              children: [
                for (final physical in online)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      physical.domain.isNotEmpty
                          ? physical.domain
                          : physical.exitIp,
                      style: Ember.body,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: physical.load != null
                        ? Text('load ${physical.load}%', style: Ember.caption)
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _pingChip(proton, physical),
                        IconButton(
                          tooltip: 'Ping this server',
                          icon: const Icon(
                            Icons.speed_rounded,
                            color: Ember.orange,
                          ),
                          onPressed: proton.pinging.contains(physical.id)
                              ? null
                              : () => proton.pingServer(logical, physical),
                        ),
                        if (proton.selectedPhysicalId == physical.id)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Ember.orange,
                          ),
                      ],
                    ),
                    onTap: () => proton.selectServer(logical, physical),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class ProtonAboutView extends StatelessWidget {
  const ProtonAboutView({super.key, required this.proton});
  final ProtonController proton;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: proton,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text('Account', style: Ember.hero),
          const SizedBox(height: 14),
          MapGlass(
            blur: false,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Proton', style: Ember.heading),
                const SizedBox(height: 6),
                Text(
                  proton.signedIn
                      ? '${proton.username}'
                            '${proton.planName.isNotEmpty ? ' · ${proton.planName}' : ''}'
                            '\nTier ${proton.maxTier} · up to '
                            '${proton.maxConnect} connection'
                            '${proton.maxConnect == 1 ? '' : 's'}'
                      : 'Not signed in.',
                  style: Ember.body,
                ),
                const SizedBox(height: 12),
                if (!proton.signedIn)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Ember.orange,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProtonSignInPage(proton: proton),
                      ),
                    ),
                    child: const Text('Sign in to Proton'),
                  )
                else
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: proton.serversLoading
                            ? null
                            : proton.refreshAccountAndServers,
                        child: const Text('Refresh servers'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () async {
                          await proton.signOut();
                        },
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                if (proton.lastError != null) ...[
                  const SizedBox(height: 10),
                  SelectableText(proton.lastError!, style: Ember.body),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Unofficial client — not affiliated with Proton. '
            'Sign-in uses Proton\'s SRP protocol: your password '
            'never leaves this device and is never stored. '
            'Session tokens and the WireGuard key stay in the '
            'app\'s secure vault. Free accounts can use one '
            'connection at a time; picking a free country here '
            'may stop working if Proton enforces its random '
            'assignment. Reference shape: Proton VPN-Next by '
            'SMH01-MOD-NEXT.',
            style: Ember.caption,
          ),
        ],
      ),
    );
  }
}

/// Sign-in form: credentials → (captcha WebView) → (TOTP) →
/// done. The password lives only in this page's field.
class ProtonSignInPage extends StatefulWidget {
  const ProtonSignInPage({super.key, required this.proton});
  final ProtonController proton;

  @override
  State<ProtonSignInPage> createState() => _ProtonSignInPageState();
}

class _ProtonSignInPageState extends State<ProtonSignInPage> {
  final _user = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  String? _captchaHandledFor;
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    _user.text = widget.proton.username;
    widget.proton.addListener(_onStage);
  }

  @override
  void dispose() {
    // Leaving the form cancels an unfinished sign-in: a
    // login landing after the user backed out must not
    // silently sign them in.
    if (widget.proton.loginStage != ProtonLoginStage.done) {
      widget.proton.cancelLogin();
    }
    widget.proton.removeListener(_onStage);
    _user.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _onStage() {
    final proton = widget.proton;
    if (!mounted || _popped) return;
    if (proton.loginStage == ProtonLoginStage.done && proton.signedIn) {
      _popped = true;
      Navigator.of(context).pop();
      return;
    }
    if (proton.loginStage == ProtonLoginStage.captcha &&
        proton.captchaWebUrl != null &&
        _captchaHandledFor != proton.captchaWebUrl) {
      _captchaHandledFor = proton.captchaWebUrl;
      unawaited(_runCaptcha());
    }
  }

  Future<void> _runCaptcha() async {
    final proton = widget.proton;
    final token = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ProtonCaptchaPage(
          webUrl: proton.captchaWebUrl!,
          uid: proton.captchaUid,
        ),
      ),
    );
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      // Honest dead end with a retry path: the form stays, the
      // error names the captcha, Sign in restarts cleanly.
      proton.cancelLogin();
      return;
    }
    _captchaHandledFor = null;
    await proton.resumeAfterCaptcha(_password.text, token);
  }

  @override
  Widget build(BuildContext context) {
    final proton = widget.proton;
    return Scaffold(
      backgroundColor: MapUi.baseBottom,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Sign in to Proton'),
      ),
      body: ListenableBuilder(
        listenable: proton,
        builder: (context, _) {
          final working = proton.busy;
          final twoFactor = proton.loginStage == ProtonLoginStage.twoFactor;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Text(
                'Your password never leaves this device — sign-in '
                'uses Proton\'s SRP proof. Proton may ask for a '
                'captcha or a two-factor code.',
                style: Ember.caption,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _user,
                enabled: !working && !twoFactor,
                autocorrect: false,
                style: Ember.body,
                decoration: const InputDecoration(
                  labelText: 'Proton username or email',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                enabled: !working && !twoFactor,
                obscureText: true,
                autocorrect: false,
                style: Ember.body,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  isDense: true,
                ),
              ),
              if (twoFactor) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _code,
                  enabled: !working,
                  keyboardType: TextInputType.number,
                  autocorrect: false,
                  style: Ember.body,
                  decoration: const InputDecoration(
                    labelText: 'Two-factor code (TOTP)',
                    isDense: true,
                  ),
                ),
              ],
              if (proton.lastError != null) ...[
                const SizedBox(height: 12),
                SelectableText(proton.lastError!, style: Ember.body),
              ],
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Ember.orange,
                  foregroundColor: Colors.black,
                ),
                onPressed: working
                    ? null
                    : () {
                        if (twoFactor) {
                          unawaited(proton.submitTwoFactor(_code.text));
                        } else {
                          _captchaHandledFor = null;
                          unawaited(proton.login(_user.text, _password.text));
                        }
                      },
                child: Text(
                  working
                      ? 'Working…'
                      : twoFactor
                      ? 'Verify code'
                      : 'Sign in',
                ),
              ),
              if (proton.loginStage == ProtonLoginStage.captcha)
                TextButton(
                  onPressed: working ? null : () => unawaited(_runCaptcha()),
                  child: const Text('Open the verification page again'),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Proton's human-verification page, locked to Proton verify
/// hosts, with the session headers the token binds to. Returns
/// the solved token, or null when the user backs out / the
/// page cannot load (the sign-in form then offers a retry).
class ProtonCaptchaPage extends StatefulWidget {
  const ProtonCaptchaPage({super.key, required this.webUrl, this.uid});
  final String webUrl;
  final String? uid;

  @override
  State<ProtonCaptchaPage> createState() => _ProtonCaptchaPageState();
}

class _ProtonCaptchaPageState extends State<ProtonCaptchaPage> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _failed = false;
  bool _finished = false;

  static bool _allowedHost(String url) => protonCaptchaHostAllowed(url);

  void _finish(String? token) {
    if (_finished || !mounted) return;
    _finished = true;
    Navigator.of(context).pop(token);
  }

  void _onBridgeMessage(String message) {
    // Shapes seen in the wild: JSON with payload.token, JSON
    // with token, or the bare token string.
    try {
      final decoded = jsonDecode(message);
      if (decoded is Map) {
        final payload = decoded['payload'];
        if (payload is Map && payload['token'] is String) {
          _finish(payload['token'] as String);
          return;
        }
        if (decoded['token'] is String) {
          _finish(decoded['token'] as String);
          return;
        }
      }
    } catch (_) {}
    if (message.contains('HUMAN_VERIFICATION_SUCCESS')) {
      final match = RegExp(r'[A-Za-z0-9_\-]{20,}').allMatches(message);
      if (match.isNotEmpty) _finish(match.last.group(0));
    }
  }

  @override
  void initState() {
    super.initState();
    if (!protonCaptchaHostAllowed(widget.webUrl)) {
      // Refuse before any load: no header leaves to a
      // non-Proton host, and the form offers its retry.
      _loading = false;
      _failed = true;
      _controller = WebViewController();
      return;
    }
    final uri = Uri.parse(widget.webUrl);
    final url = uri
        .replace(
          queryParameters: {
            ...uri.queryParameters,
            'embed': 'true',
            'theme': '1',
            'vpn': 'true',
          },
        )
        .toString();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(protonUserAgent)
      ..addJavaScriptChannel(
        'CaptchaBridge',
        onMessageReceived: (m) => _onBridgeMessage(m.message),
      )
      ..addJavaScriptChannel(
        'HUMAN_VERIFICATION_SUCCESS',
        onMessageReceived: (m) => _onBridgeMessage(m.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _failed = false;
              });
            }
          },
          onPageFinished: (_) async {
            if (mounted) setState(() => _loading = false);
            // Bridge window.postMessage (the embed contract)
            // into the Dart channel. Verify hosts only — the
            // navigation delegate enforces that.
            try {
              await _controller.runJavaScript(
                'window.addEventListener("message", function(e) {'
                '  try {'
                '    var h = new URL(e.origin).hostname;'
                '    if (h !== "proton.me" && !h.endsWith(".proton.me")) return;'
                '    CaptchaBridge.postMessage('
                '      typeof e.data === "string" ? e.data'
                '      : JSON.stringify(e.data));'
                '  } catch (_) {}'
                '});',
              );
            } catch (_) {}
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame != false && mounted) {
              setState(() {
                _loading = false;
                _failed = true;
              });
            }
          },
          onNavigationRequest: (request) {
            if (!request.isMainFrame) {
              return NavigationDecision.navigate;
            }
            return _allowedHost(request.url)
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(
        Uri.parse(url),
        headers: {
          'x-pm-appversion': protonAppVersion,
          'x-pm-apiversion': '4',
          if (widget.uid != null) 'x-pm-uid': widget.uid!,
        },
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MapUi.baseBottom,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Proton verification'),
      ),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(color: Ember.orange),
          if (_failed)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'The Proton verification page could not be '
                    'loaded on this network. Go back and try the '
                    'sign-in again, or try another network.',
                    style: Ember.body,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => _finish(null),
                    child: const Text('Back to sign-in'),
                  ),
                ],
              ),
            ),
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}
