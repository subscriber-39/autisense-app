import 'dart:async';

import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../state/support_controller.dart';
import '../services/notification_service.dart';

class SupportScope extends InheritedNotifier<SupportController> {
  const SupportScope({
    super.key,
    required SupportController? controller,
    required super.child,
  }) : super(notifier: controller);
  static SupportController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SupportScope>()?.notifier;
}

class SupportHost extends StatefulWidget {
  const SupportHost({super.key, required this.child});
  final Widget child;
  @override
  State<SupportHost> createState() => _SupportHostState();
}

class _SupportHostState extends State<SupportHost> with WidgetsBindingObserver {
  SupportController? controller;
  String? keyValue;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    final child = app.selectedChild;
    final key = child == null ? null : '${app.user?.uid}/${child.id}';
    if (key == keyValue) return;
    controller?.removeListener(changed);
    controller?.dispose();
    controller = null;
    keyValue = key;
    unawaited(SupportNotifications.instance.cancel().catchError((Object _) {}));
    if (child != null) {
      controller = SupportController(
        repository: app.supportRepository,
        parentId: child.parentId,
        childId: child.id,
      )..addListener(changed);
      unawaited(controller!.load());
    }
  }

  void changed() {
    final c = controller;
    if (c != null && !c.loading && !c.busy && c.error == null) {
      unawaited(
        SupportNotifications.instance
            .refresh('$keyValue', c.data, c.policy)
            .catchError((Object _) {}),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(controller?.load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller?.removeListener(changed);
    controller?.dispose();
    unawaited(SupportNotifications.instance.cancel().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SupportScope(controller: controller, child: widget.child);
}
