import 'dart:async';

// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/jamendo_provider.dart';
import '../domain/online_entities.dart';
import '../domain/online_errors.dart';

class JamendoSearchScreen extends StatefulWidget {
  const JamendoSearchScreen({
    super.key,
    required this.tr,
    required this.accent,
    this.provider,
  });

  final String Function(String) tr;
  final Color accent;
  final JamendoProvider? provider;

  @override
  State<JamendoSearchScreen> createState() => _JamendoSearchScreenState();
}

class _JamendoSearchScreenState extends State<JamendoSearchScreen> {
  late final JamendoProvider _provider;
  final _controller = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  String? _error;
  List<OnlineTrack> _tracks = const [];
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    _provider = widget.provider ?? JamendoProvider();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    if (widget.provider == null) _provider.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(value));
  }

  Future<void> _search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _loading = false;
        _error = null;
        _tracks = const [];
      });
      return;
    }
    final token = ++_requestToken;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _provider.searchTracks(
        OnlineSearchRequest(query: q, limit: 20),
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _tracks = result.items;
        _loading = false;
      });
    } on OnlineException catch (e) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
        _tracks = const [];
      });
    } catch (_) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _error = widget.tr('Something went wrong.');
        _tracks = const [];
      });
    }
  }

  String _friendlyError(OnlineException e) {
    switch (e.kind) {
      case OnlineErrorKind.missingConfiguration:
        return widget.tr('Jamendo client ID is not configured.');
      case OnlineErrorKind.offline:
        return widget.tr('No internet connection.');
      case OnlineErrorKind.timeout:
        return widget.tr('The request timed out.');
      case OnlineErrorKind.rateLimited:
        return widget.tr('Too many requests. Try again later.');
      case OnlineErrorKind.invalidResponse:
        return widget.tr('Received an invalid response.');
      default:
        return widget.tr('Could not load online results.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _provider.config;
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A0A),
        title: Text(widget.tr('Online Music (Jamendo)')),
      ),
      body: Column(
        children: [
          if (!config.isConfigured)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Text(
                widget.tr(
                  'Jamendo client ID is missing. Add --dart-define=JAMENDO_CLIENT_ID=... before using online search.',
                ),
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              onChanged: _onChanged,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: widget.tr('Search Jamendo tracks'),
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                filled: true,
                fillColor: const Color(0xFF161616),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          Expanded(
            child: _tracks.isEmpty && !_loading && _error == null
                ? Center(
                    child: Text(
                      widget.tr('Search for independent music from Jamendo.'),
                      style: const TextStyle(color: Colors.white54),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    itemCount: _tracks.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: Colors.white10),
                    itemBuilder: (context, index) {
                      final t = _tracks[index];
                      return ListTile(
                        leading: t.artwork == null
                            ? CircleAvatar(
                                backgroundColor: const Color(0xFF222222),
                                child: Icon(
                                  Icons.music_note,
                                  color: widget.accent,
                                ),
                              )
                            : ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  t.artwork!.url,
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 48,
                                    height: 48,
                                    color: const Color(0xFF222222),
                                    child: Icon(
                                      Icons.music_note,
                                      color: widget.accent,
                                    ),
                                  ),
                                ),
                              ),
                        title: Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          [t.primaryArtist, t.album?.name]
                              .whereType<String>()
                              .where((s) => s.isNotEmpty)
                              .join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white60),
                        ),
                        trailing: const Icon(
                          Icons.open_in_new,
                          color: Colors.white38,
                          size: 18,
                        ),
                        onTap: t.sourcePageUrl == null
                            ? null
                            : () {
                                // Metadata-only action for Phase 03: open source page via browser channel is handled elsewhere;
                                // keep this screen safe/read-only.
                                showModalBottomSheet<void>(
                                  context: context,
                                  backgroundColor: const Color(0xFF141414),
                                  builder: (_) => Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.title,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          t.primaryArtist,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                          ),
                                        ),
                                        if (t.licenseUrl != null) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'License: ${t.licenseUrl}',
                                            style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                        if (t.sourcePageUrl != null) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'Source: ${t.sourcePageUrl}',
                                            style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 12),
                                        Text(
                                          widget.tr(
                                            'Playback is disabled until Jamendo permission/attribution requirements are confirmed by the owner.',
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
