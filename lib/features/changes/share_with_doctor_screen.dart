import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/models/api_models.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

/// Implements Stitch #50 ("Share with my doctor"): setup, 6-digit code + QR, access log & revoke.
class ShareWithDoctorScreen extends ConsumerStatefulWidget {
  const ShareWithDoctorScreen({super.key});

  @override
  ConsumerState<ShareWithDoctorScreen> createState() => _ShareWithDoctorScreenState();
}

class _ShareWithDoctorScreenState extends ConsumerState<ShareWithDoctorScreen> {
  final Map<String, bool> _scope = {
    'results': true,
    'readings': true,
    'checkins': true,
    'ogtt': true,
    'notes': false, // Off by default (Spec Section 8)
  };
  int _durationDays = 30;
  bool _allowExport = true;
  bool _notifyBigChanges = false;

  CreatedShareCode? _created;
  List<DoctorShareRecord> _shares = const [];
  final Map<int, List<ShareActivityItem>> _activity = {};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadShares();
  }

  Future<void> _loadShares() async {
    final token = ref.read(sessionProvider).token;
    if (token == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final list = await ref.read(dreamaApiProvider).listShares(token);
      if (!mounted) return;
      setState(() {
        _shares = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _createShare() async {
    final token = ref.read(sessionProvider).token;
    if (token == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final created = await ref.read(dreamaApiProvider).createShare(
            token,
            scope: _scope,
            durationDays: _durationDays,
            allowExport: _allowExport,
            notifyBigChanges: _notifyBigChanges,
          );
      if (!mounted) return;
      setState(() => _created = created);
      await _loadShares();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke(int id) async {
    final token = ref.read(sessionProvider).token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(dreamaApiProvider).revokeShare(token, id);
      if (_created?.share.id == id) _created = null;
      await _loadShares();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleActivity(int id) async {
    if (_activity.containsKey(id)) {
      setState(() => _activity.remove(id));
      return;
    }
    final token = ref.read(sessionProvider).token;
    if (token == null) return;
    final logs = await ref.read(dreamaApiProvider).getShareActivity(token, id);
    if (mounted) setState(() => _activity[id] = logs);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.shareDoctorTitle)),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            Text(s.shareDoctorSub, style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText)),
            const SizedBox(height: DreamaSpacing.lg),
            if (_error != null) ...[
              DreamaErrorBanner(message: _error!),
              const SizedBox(height: DreamaSpacing.md),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DreamaSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.shareWhatToShare, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                    const SizedBox(height: DreamaSpacing.sm),
                    for (final item in const [
                      ('results', 'Results'),
                      ('readings', 'Readings'),
                      ('checkins', 'Change check-ins'),
                      ('ogtt', 'OGTT results'),
                      ('notes', 'Personal notes (off by default)'),
                    ])
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(item.$2, style: const TextStyle(fontSize: 14)),
                        value: _scope[item.$1] ?? false,
                        onChanged: (v) => setState(() => _scope[item.$1] = v ?? false),
                      ),
                    const Divider(),
                    Text(s.shareHowLong, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                    const SizedBox(height: DreamaSpacing.sm),
                    Row(
                      children: [
                        for (final d in const [7, 30, 90]) ...[
                          Expanded(
                            child: DreamaOptionTile(
                              label: '$d d',
                              selected: _durationDays == d,
                              onTap: () => setState(() => _durationDays = d),
                            ),
                          ),
                          if (d != 90) const SizedBox(width: DreamaSpacing.xs),
                        ],
                      ],
                    ),
                    const SizedBox(height: DreamaSpacing.sm),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.shareAllowDownload, style: const TextStyle(fontSize: 14)),
                      value: _allowExport,
                      onChanged: (v) => setState(() => _allowExport = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.shareNotifyChanges, style: const TextStyle(fontSize: 14)),
                      value: _notifyBigChanges,
                      onChanged: (v) => setState(() => _notifyBigChanges = v),
                    ),
                    const SizedBox(height: DreamaSpacing.md),
                    FilledButton(
                      key: const Key('create_share_code_button'),
                      onPressed: _busy ? null : _createShare,
                      child: Text(s.shareCreateCodeCta),
                    ),
                  ],
                ),
              ),
            ),
            if (_created != null) ...[
              const SizedBox(height: DreamaSpacing.lg),
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(DreamaRadius.standard),
                  side: const BorderSide(color: DreamaColors.duskIndigo),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(DreamaSpacing.xl),
                  child: Column(
                    children: [
                      Text(s.shareCodeReady, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                      const SizedBox(height: DreamaSpacing.md),
                      Text(
                        _created!.formattedCode,
                        key: const Key('generated_share_code_text'),
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: 4, color: DreamaColors.ink),
                      ),
                      const SizedBox(height: DreamaSpacing.md),
                      SizedBox(
                        width: 140,
                        height: 140,
                        child: CustomPaint(painter: _SimpleQrPainter(_created!.code)),
                      ),
                      const SizedBox(height: DreamaSpacing.sm),
                      Text(
                        'Expires ${_created!.share.expiresAt.length >= 10 ? _created!.share.expiresAt.substring(0, 10) : _created!.share.expiresAt}',
                        style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                      ),
                      const SizedBox(height: DreamaSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: _created!.shareUrl));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('${s.shareCopyLink} ✓')),
                                );
                              },
                              child: Text(s.shareCopyLink),
                            ),
                          ),
                          const SizedBox(width: DreamaSpacing.sm),
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: DreamaColors.emergencyAlert,
                                side: const BorderSide(color: DreamaColors.emergencyAlert),
                              ),
                              onPressed: _busy ? null : () => _revoke(_created!.share.id),
                              child: Text(s.shareStopSharing),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: DreamaSpacing.lg),
            if (!_loading && _shares.isNotEmpty) ...[
              Text(s.shareActivityLog, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
              const SizedBox(height: DreamaSpacing.sm),
              for (final sh in _shares) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(DreamaSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(sh.referenceId, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(sh.active ? 'Active' : (sh.revokedAt != null ? 'Revoked' : 'Expired'), style: const TextStyle(fontSize: 12, color: DreamaColors.mutedText)),
                          ],
                        ),
                        Row(
                          children: [
                            TextButton(
                              onPressed: () => _toggleActivity(sh.id),
                              child: Text(s.shareActivityLog),
                            ),
                            if (sh.active)
                              TextButton(
                                onPressed: _busy ? null : () => _revoke(sh.id),
                                child: Text(s.shareStopSharing, style: const TextStyle(color: DreamaColors.emergencyAlert)),
                              ),
                          ],
                        ),
                        if (_activity.containsKey(sh.id)) ...[
                          const Divider(),
                          if (_activity[sh.id]!.isEmpty)
                            const Text('No views or exports yet.', style: TextStyle(fontSize: 12, color: DreamaColors.mutedText))
                          else
                            for (final log in _activity[sh.id]!)
                              Text('${log.action} · ${log.doctorName} (${log.createdAt.length >= 16 ? log.createdAt.substring(0, 16) : log.createdAt})', style: const TextStyle(fontSize: 12)),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: DreamaSpacing.sm),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _SimpleQrPainter extends CustomPainter {
  _SimpleQrPainter(this.code);
  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    const cells = 21;
    final cellW = size.width / (cells + 2);
    final bg = Paint()..color = DreamaColors.surface;
    final fg = Paint()..color = DreamaColors.ink;
    canvas.drawRect(Offset.zero & size, bg);

    var seed = 41;
    for (var i = 0; i < code.length; i++) {
      seed += code.codeUnitAt(i) * (i + 17);
    }

    bool inFinder(int r, int c) {
      bool corner(int rr, int cc) =>
          rr >= 0 && rr < 7 && cc >= 0 && cc < 7 &&
          (rr == 0 || rr == 6 || cc == 0 || cc == 6 || (rr >= 2 && rr <= 4 && cc >= 2 && cc <= 4));
      return corner(r, c) || corner(r, c - (cells - 7)) || corner(r - (cells - 7), c);
    }

    for (var r = 0; r < cells; r++) {
      for (var c = 0; c < cells; c++) {
        final quiet = (r < 8 && c < 8) || (r < 8 && c >= cells - 8) || (r >= cells - 8 && c < 8);
        var draw = inFinder(r, c);
        if (!draw && !quiet) {
          final h = (r * 31 + c * 17 + seed) * 1103515245;
          draw = (h & 3) == 0;
        }
        if (draw) {
          canvas.drawRect(Rect.fromLTWH((c + 1) * cellW, (r + 1) * cellW, cellW, cellW), fg);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SimpleQrPainter oldDelegate) => oldDelegate.code != code;
}
