import 'overlay_drag_handle.dart';
// lib/widgets/system_overlay_entrypoint.dart
import 'package:flutter/material.dart';

import '../ui/tiki_theme.dart';

import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import 'dart:convert';
import 'dart:async';

import '../models/contact_model.dart';
import '../models/user_model.dart';
import '../services/screen_capture_service.dart';
import '../services/openrouter_service.dart';
import '../services/storage_service.dart';
import '../services/feature_access.dart';
import 'recommendation_dialog.dart';
import 'reply_instructions_field.dart';
import 'moonchul_dialog.dart';
import 'thinking_indicator.dart';

/// [역할 설명]: 앱을 나갔을 때나 백그라운드, 다른 앱(카톡 등) 위에서 독립적으로 실행되는
/// 시스템 오버레이 윈도우의 최상위 진입점(EntryPoint)입니다.
/// @pragma('vm:entry-point') 어노테이션을 통해 Flutter 엔진이 앱과 독립된 별도 프로세스로 구동합니다.
@pragma('vm:entry-point')
void overlayMain() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Tiki.theme,
      home: const SystemOverlayFloatingUI(),
    ),
  );
}

class SystemOverlayFloatingUI extends StatefulWidget {
  const SystemOverlayFloatingUI({super.key});

  @override
  State<SystemOverlayFloatingUI> createState() =>
      _SystemOverlayFloatingUIState();
}

class _SystemOverlayFloatingUIState extends State<SystemOverlayFloatingUI> {
  bool _isExpanded = false;
  bool _busy = false;
  bool _openingFeature = false;
  bool _returnToMenu = false;
  int _session = 0;
  String _stage = 'Preparing images';
  int _elapsed = 0;
  Timer? _timer;
  StreamSubscription<dynamic>? _subscription;
  ContactModel? _targetContact;
  final OpenRouterService _openRouterService = OpenRouterService();

  @override
  void initState() {
    super.initState();
    // 메인 앱으로부터 전달받은 타겟 상대방 정보 수신
    _subscription = FlutterOverlayWindow.overlayListener.listen((event) {
      if (!mounted) return;
      if (event != null) {
        try {
          final map = event is String ? json.decode(event) : event;
          if (map is! Map) return;
          if (map['action'] == 'start') {
            _session++;
            _timer?.cancel();
            Navigator.of(context).popUntil((route) => route.isFirst);
            final target = map['target'];
            setState(() {
              _isExpanded = false;
              _busy = false;
              _openingFeature = false;
              _returnToMenu = false;
              _stage = 'Preparing images';
              _elapsed = 0;
              _targetContact = target is Map
                  ? ContactModel.fromMap(Map<String, dynamic>.from(target))
                  : null;
            });
            return;
          }
          if (_busy) return;
          setState(() {
            _targetContact =
                ContactModel.fromMap(Map<String, dynamic>.from(map));
          });
        } catch (_) {}
      }
    });
  }

  /// 선택 화면부터 결과창을 닫을 때까지 한 작업만 허용합니다.
  /// 창 크기 복원도 작업이 끝난 뒤에만 수행하여 중복 호출 간 충돌을 막습니다.
  Future<void> _handleAnalyze() async {
    if (_busy) return;
    final session = _session;
    setState(() {
      _busy = true;
      _returnToMenu = false;
      _stage = 'Preparing images';
      _elapsed = 0;
    });
    final timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && session == _session) setState(() => _elapsed++);
    });
    _timer = timer;
    try {
      await _runAnalyze(session);
    } finally {
      timer.cancel();
      if (mounted && session == _session) {
        try {
          await FlutterOverlayWindow.updateFlag(OverlayFlag.defaultFlag);
          if (session == _session) {
            await FlutterOverlayWindow.resizeOverlay(
                _returnToMenu ? 260 : 76, _returnToMenu ? 270 : 76, true);
          }
        } finally {
          if (mounted && session == _session) {
            setState(() {
              _busy = false;
              _isExpanded = _returnToMenu;
            });
          }
        }
      }
    }
  }

  Future<void> _openFeature(Future<void> Function() open) async {
    if (_busy || _openingFeature) return;
    final session = _session;
    _openingFeature = true;
    var acquired = false;
    try {
      acquired = await FeatureAccess.acquire();
      if (!mounted || session != _session) return;
      if (!acquired) {
        await showDialog<void>(
          context: context,
          barrierColor: Colors.transparent,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Analysis already open'),
            content: const Text('Close the analysis screen in the app first.'),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
          ),
        );
        return;
      }
      await open();
    } finally {
      if (session == _session) {
        if (acquired) await FeatureAccess.release();
        _openingFeature = false;
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _runAnalyze(int session) async {
    while (mounted && session == _session) {
      setState(() => _isExpanded = false);
      await FlutterOverlayWindow.resizeOverlay(340, 520, false);
      if (!mounted || session != _session) return;
      final source = await showDialog<String>(
        context: context,
        barrierColor: Colors.transparent,
        builder: (context) => AlertDialog(
          title: const OverlayDragHandle(
              child: Text('Choose a conversation image')),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.pop(context, 'back'),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back'),
            )
          ],
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
                leading: const Icon(Icons.screenshot),
                title: const Text('Capture screen'),
                onTap: () => Navigator.pop(context, 'capture')),
            ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Attach images (up to 3)'),
                onTap: () => Navigator.pop(context, 'gallery')),
          ]),
        ),
      );
      if (!mounted || session != _session) return;
      if (source == 'back') {
        _returnToMenu = true;
        return;
      }
      if (source == null || !mounted) {
        await FlutterOverlayWindow.resizeOverlay(76, 76, true);
        return;
      }
      // Keep a small cancel control reachable while the gallery is open. Hide
      // only for screen capture, where the bubble would appear in the screenshot.
      if (source != 'capture') {
        await FlutterOverlayWindow.resizeOverlay(76, 76, true);
        if (!mounted || session != _session) return;
      }
      try {
        final List<String> images;
        if (source == 'capture') {
          String? image;
          try {
            await FlutterOverlayWindow.setCaptureVisibility(false);
            if (!mounted || session != _session) return;
            image = await ScreenCaptureService.captureScreenAsBase64();
          } finally {
            if (session == _session) {
              await FlutterOverlayWindow.setCaptureVisibility(true);
            }
          }
          images = [if (image != null) image];
        } else {
          images = await ScreenCaptureService.pickImagesAsBase64(maxImages: 3) ?? [];
        }
        if (!mounted || session != _session || images.isEmpty) return;
        if (images.length > 3) throw StateError('Choose up to 3 images.');
        await FlutterOverlayWindow.resizeOverlay(340, 520, false);
        if (!mounted || session != _session) return;
        await FlutterOverlayWindow.updateFlag(OverlayFlag.focusPointer);
        if (!mounted || session != _session) return;
        final storage = StorageService();
        final user = await storage.getCurrentUser(refresh: true);
        final contacts = await storage.getContacts();
        var selected =
            contacts.where((c) => c.id == _targetContact?.id).firstOrNull;
        if (!mounted || session != _session) return;
        final instructions = await showReplyPreview(
          context,
          contacts: contacts,
          initialTarget: selected,
          onTargetChanged: (c) => selected = c,
          images: images,
          isCapture: source == 'capture',
          barrierColor: Colors.transparent,
          isSystemOverlay: true,
        );
        if (!mounted || session != _session) return;
        await FlutterOverlayWindow.updateFlag(OverlayFlag.defaultFlag);
        if (!mounted || session != _session) return;
        if (instructions == null) continue;
        setState(() {
          _stage = 'Analyzing the conversation';
          _elapsed = 0;
        });
        final target = selected;
        final replies = await _openRouterService.getChatRecommendations(
          base64Images: images,
          targetContact: target,
          user: user,
          additionalInstructions: instructions,
        );
        if (!mounted || session != _session) return;
        setState(() => _stage = 'Analysis complete');
        await showDialog<void>(
          context: context,
          barrierColor: Colors.transparent,
          builder: (_) => RecommendationDialog(
            targetName: target?.name ?? 'this conversation',
            recommendations: replies,
            isSystemOverlay: true,
          ),
        );
      } catch (error) {
        if (!mounted || session != _session) return;
        await FlutterOverlayWindow.resizeOverlay(340, 520, false);
        if (!mounted || session != _session) return;
        await showDialog(
            context: context,
            barrierColor: Colors.transparent,
            builder: (context) => AlertDialog(
                  title: const OverlayDragHandle(
                      child: Text('Could not start analysis')),
                  content: Text(error is StateError
                      ? error.message
                      : error is PlatformException
                          ? (error.message ?? 'Could not open the image.')
                          : 'Screen capture or image selection is unavailable.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('OK'))
                  ],
                ));
      }
      return;
    }
  }

  // 2. 문철 실행 (과실 분석)
  Future<void> _handleMoonchul() async {
    if (_busy) return;
    final session = _session;
    setState(() {
      _isExpanded = false;
      _busy = true;
      _stage = 'Opening Referee';
      _elapsed = 0;
    });
    try {
      final user = await StorageService().getCurrentUser(refresh: true);
      final contacts = await StorageService().getContacts();
      if (!mounted || session != _session) return;
      await FlutterOverlayWindow.resizeOverlay(340, 620, false);
      if (!mounted || session != _session) return;
      await FlutterOverlayWindow.updateFlag(OverlayFlag.focusPointer);
      if (!mounted || session != _session) return;
      await showDialog<void>(
        context: context,
        barrierColor: Colors.transparent,
        builder: (ctx) => MoonchulDialog(
          contacts: contacts,
          targetContact:
              contacts.where((c) => c.id == _targetContact?.id).firstOrNull,
          openRouterService: _openRouterService,
          isSystemOverlay: true,
          judgmentStyle: user?.judgmentStyle ?? JudgmentStyle.balanced,
        ),
      );
    } finally {
      if (mounted && session == _session) {
        try {
          await FlutterOverlayWindow.updateFlag(OverlayFlag.defaultFlag);
          if (session == _session) {
            await FlutterOverlayWindow.resizeOverlay(260, 270, true);
          }
        } finally {
          if (mounted && session == _session) {
            setState(() {
              _busy = false;
              _isExpanded = true;
            });
          }
        }
      }
    }
  }

  // 3. 나가기 (시스템 오버레이 창 닫기)
  Future<void> _handleClose() async {
    if (_busy) return;
    setState(() => _isExpanded = false);
    await FlutterOverlayWindow.closeOverlay();
  }

  @override
  Widget build(BuildContext context) {
    // A transparent dialog barrier exposes anything painted behind the dialog.
    if (ModalRoute.isCurrentOf(context) == false) {
      return const SizedBox.shrink();
    }
    return Material(
      color: Colors.transparent,
      child: Center(
        child: _busy
            ? _buildProgress()
            : _isExpanded
                ? _buildExpandedMenu()
                : _buildFloatingIcon(),
      ),
    );
  }

  /// 서버는 진행률을 제공하지 않으므로 가짜 백분율 대신 단계와 경과 시간을 표시합니다.
  Widget _buildProgress() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 120 || constraints.maxHeight < 100) {
          return Tooltip(
            message: 'Back',
            child: GestureDetector(
              onTap: _stage == 'Preparing images'
                  ? ScreenCaptureService.cancelImageRequest
                  : null,
              child: const SizedBox(
                width: 60,
                height: 60,
                child: Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(),
                  Icon(Icons.arrow_back),
                ]),
              ),
            ),
          );
        }
        return Container(
          width: 280,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_stage == 'Analyzing the conversation')
                const ThinkingIndicator(label: 'Thinking of replies…')
              else
                const CircularProgressIndicator(),
              const SizedBox(height: 16),
              OverlayDragHandle(
                  priority: 0,
                  child: Text(
                    _stage,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  )),
              const SizedBox(height: 8),
              Text('Elapsed: ${_elapsed}s'),
              if (_stage == 'Analyzing the conversation' && _elapsed >= 30)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Waiting for the AI response.',
                    style: TextStyle(color: Colors.black54),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFloatingIcon() {
    return GestureDetector(
      onTap: () async {
        if (_busy) return;
        await FlutterOverlayWindow.resizeOverlay(260, 270, true);
        if (mounted) setState(() => _isExpanded = true);
      },
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: Tiki.blue,
          shape: BoxShape.circle,
          boxShadow: const [Tiki.shadow],
          border: Border.all(color: Tiki.ink, width: 2),
        ),
        child: const Icon(Icons.chat_bubble_outline, color: Tiki.ink, size: 28),
      ),
    );
  }

  Widget _buildExpandedMenu() {
    return SizedBox(
      width: 238,
      child: TikiPanel(
        color: Tiki.paper,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TikiTalk',
                          style: Tiki.display.copyWith(fontSize: 20),
                        ),
                        if (_targetContact != null)
                          Text(
                            'Target: ${_targetContact!.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(Icons.close, color: Tiki.ink, size: 20),
                    onPressed: () async {
                      setState(() => _isExpanded = false);
                      await FlutterOverlayWindow.resizeOverlay(76, 76, true);
                    },
                  ),
                ],
              ),
              const Divider(height: 12),
              ElevatedButton.icon(
                style: Tiki.filled(),
                onPressed: () => _openFeature(_handleAnalyze),
                icon: const Icon(Icons.auto_awesome, size: 16),
                label: const Text(
                  'Reply Suggestions',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 6),
              ElevatedButton.icon(
                style: Tiki.filled(Tiki.coral),
                onPressed: () => _openFeature(_handleMoonchul),
                icon: const Icon(Icons.balance, size: 16),
                label: const Text(
                  'Referee',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _handleClose,
                icon: const Icon(Icons.power_settings_new, size: 16),
                label: const Text('Turn off assistant'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
