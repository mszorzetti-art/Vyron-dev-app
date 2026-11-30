import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/operations_settings_models.dart';
import '../../domain/models/vyron_enums.dart';
import '../i18n/domain_labels.dart';

enum OsNotificationPermissionStatus {
  granted,
  denied,
  permanentlyDenied,
  notRequired,
  unsupported,
}

enum OsRingerMode { normal, vibrate, silent, unknown }

enum OsInterruptionFilter { all, priority, none, alarms, unknown }

enum LocalDispatchReason {
  dispatched,
  alreadyDispatched,
  permissionDenied,
  notificationsDisabled,
  channelDisabled,
  unsupported,
  error,
}

@immutable
class OsNotificationStatus {
  const OsNotificationStatus({
    required this.supported,
    required this.apiLevel,
    this.packageName = '',
    this.appLabel = '',
    required this.permissionStatus,
    required this.areNotificationsEnabled,
    required this.channelId,
    required this.channelEnabled,
    required this.channelImportance,
    required this.channelSoundEnabled,
    required this.channelVibrationEnabled,
    required this.ringerMode,
    required this.interruptionFilter,
    required this.canDisplayNow,
  });

  factory OsNotificationStatus.unsupported() => const OsNotificationStatus(
    supported: false,
    apiLevel: 0,
    packageName: '',
    appLabel: '',
    permissionStatus: OsNotificationPermissionStatus.unsupported,
    areNotificationsEnabled: false,
    channelId: '',
    channelEnabled: false,
    channelImportance: 0,
    channelSoundEnabled: false,
    channelVibrationEnabled: false,
    ringerMode: OsRingerMode.unknown,
    interruptionFilter: OsInterruptionFilter.unknown,
    canDisplayNow: false,
  );

  factory OsNotificationStatus.fromMap(Map<Object?, Object?> map) {
    final permWire = map['permissionStatus'] as String? ?? 'denied';
    final perm = switch (permWire) {
      'granted' => OsNotificationPermissionStatus.granted,
      'notRequired' => OsNotificationPermissionStatus.notRequired,
      'permanentlyDenied' => OsNotificationPermissionStatus.permanentlyDenied,
      'unsupported' => OsNotificationPermissionStatus.unsupported,
      _ => OsNotificationPermissionStatus.denied,
    };
    final ringerWire = map['ringerMode'] as String? ?? 'normal';
    final ringer = switch (ringerWire) {
      'silent' => OsRingerMode.silent,
      'vibrate' => OsRingerMode.vibrate,
      'normal' => OsRingerMode.normal,
      _ => OsRingerMode.unknown,
    };
    final dndWire = map['interruptionFilter'] as String? ?? 'all';
    final dnd = switch (dndWire) {
      'all' => OsInterruptionFilter.all,
      'priority' => OsInterruptionFilter.priority,
      'none' => OsInterruptionFilter.none,
      'alarms' => OsInterruptionFilter.alarms,
      _ => OsInterruptionFilter.unknown,
    };

    return OsNotificationStatus(
      supported: map['supported'] as bool? ?? false,
      apiLevel: (map['apiLevel'] as num?)?.toInt() ?? 0,
      packageName: map['packageName'] as String? ?? '',
      appLabel: map['appLabel'] as String? ?? '',
      permissionStatus: perm,
      areNotificationsEnabled: map['areNotificationsEnabled'] as bool? ?? false,
      channelId: map['channelId'] as String? ?? '',
      channelEnabled: map['channelEnabled'] as bool? ?? false,
      channelImportance: (map['channelImportance'] as num?)?.toInt() ?? 0,
      channelSoundEnabled: map['channelSoundEnabled'] as bool? ?? false,
      channelVibrationEnabled:
          map['channelVibrationEnabled'] as bool? ?? false,
      ringerMode: ringer,
      interruptionFilter: dnd,
      canDisplayNow: map['canDisplayNow'] as bool? ?? false,
    );
  }

  final bool supported;
  final int apiLevel;
  final String packageName;
  final String appLabel;
  final OsNotificationPermissionStatus permissionStatus;
  final bool areNotificationsEnabled;
  final String channelId;
  final bool channelEnabled;
  final int channelImportance;
  final bool channelSoundEnabled;
  final bool channelVibrationEnabled;
  final OsRingerMode ringerMode;
  final OsInterruptionFilter interruptionFilter;
  final bool canDisplayNow;

  bool get isDisabled => supported && !canDisplayNow;

  bool get needsPermissionRequest =>
      supported && permissionStatus == OsNotificationPermissionStatus.denied;

  bool get needsSystemSettings =>
      supported &&
      (permissionStatus == OsNotificationPermissionStatus.permanentlyDenied ||
          !areNotificationsEnabled ||
          !channelEnabled);

  bool get isMutedByDevice =>
      ringerMode == OsRingerMode.silent ||
      interruptionFilter == OsInterruptionFilter.none ||
      interruptionFilter == OsInterruptionFilter.alarms;
}

@immutable
class NotificationTapPayload {
  const NotificationTapPayload({
    required this.notificationId,
    required this.targetModule,
    this.targetId,
    this.isSimulated = false,
  });

  factory NotificationTapPayload.fromMap(Map<Object?, Object?> map) {
    final targetIdRaw = map['targetId'] as String?;
    return NotificationTapPayload(
      notificationId: map['notificationId'] as String? ?? '',
      targetModule: NavModule.fromWire(map['targetModule'] as String?),
      targetId: (targetIdRaw != null && targetIdRaw.trim().isNotEmpty)
          ? targetIdRaw
          : null,
      isSimulated: map['isSimulated'] as bool? ?? false,
    );
  }

  final String notificationId;
  final NavModule targetModule;
  final String? targetId;
  final bool isSimulated;
}

@immutable
class LocalNotificationDispatchResult {
  const LocalNotificationDispatchResult({
    required this.dispatched,
    required this.reason,
    required this.mutedByDevice,
    required this.status,
  });

  final bool dispatched;
  final LocalDispatchReason reason;
  final bool mutedByDevice;
  final OsNotificationStatus status;
}

abstract class VyronLocalNotificationsService {
  Future<OsNotificationStatus> getStatus();

  Future<OsNotificationStatus> requestPermission();

  Future<bool> openNotificationSettings();

  Future<LocalNotificationDispatchResult> showNotification(
    NotificationItem item, {
    required UiLanguage language,
  });

  Stream<NotificationTapPayload> get onNotificationTap;

  Future<NotificationTapPayload?> consumeInitialTap();

  void dispose();
}

class MethodChannelVyronLocalNotifications
    implements VyronLocalNotificationsService {
  MethodChannelVyronLocalNotifications({
    MethodChannel? channel,
    bool? forceAndroidSupportForTest,
  }) : _channel = channel ?? const MethodChannel(channelName),
       _forceAndroidSupport = forceAndroidSupportForTest {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static const String channelName = 'com.marcuszorzetti.vyron/notifications';

  final MethodChannel _channel;
  final bool? _forceAndroidSupport;
  final StreamController<NotificationTapPayload> _tapController =
      StreamController<NotificationTapPayload>.broadcast();
  final Set<String> _dispatchedIds = <String>{};

  bool get _isAndroid =>
      _forceAndroidSupport ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  @override
  Stream<NotificationTapPayload> get onNotificationTap => _tapController.stream;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onNotificationTapped') {
      final raw = call.arguments;
      if (raw is Map<Object?, Object?>) {
        _tapController.add(NotificationTapPayload.fromMap(raw));
      }
    }
    return null;
  }

  @override
  Future<OsNotificationStatus> getStatus() async {
    if (!_isAndroid) return OsNotificationStatus.unsupported();
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'getNotificationStatus',
      );
      if (raw == null) return OsNotificationStatus.unsupported();
      return OsNotificationStatus.fromMap(raw);
    } on PlatformException {
      return OsNotificationStatus.unsupported();
    } on MissingPluginException {
      return OsNotificationStatus.unsupported();
    }
  }

  @override
  Future<OsNotificationStatus> requestPermission() async {
    if (!_isAndroid) return OsNotificationStatus.unsupported();
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'requestNotificationPermission',
      );
      if (raw == null) return OsNotificationStatus.unsupported();
      return OsNotificationStatus.fromMap(raw);
    } on PlatformException {
      return OsNotificationStatus.unsupported();
    } on MissingPluginException {
      return OsNotificationStatus.unsupported();
    }
  }

  @override
  Future<bool> openNotificationSettings() async {
    if (!_isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openNotificationSettings');
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<LocalNotificationDispatchResult> showNotification(
    NotificationItem item, {
    required UiLanguage language,
  }) async {
    if (!_isAndroid) {
      return LocalNotificationDispatchResult(
        dispatched: false,
        reason: LocalDispatchReason.unsupported,
        mutedByDevice: false,
        status: OsNotificationStatus.unsupported(),
      );
    }
    if (_dispatchedIds.contains(item.id)) {
      final status = await getStatus();
      return LocalNotificationDispatchResult(
        dispatched: false,
        reason: LocalDispatchReason.alreadyDispatched,
        mutedByDevice: status.isMutedByDevice,
        status: status,
      );
    }

    final displayTitle = item.isSimulated
        ? (language == UiLanguage.enUS
              ? '[SIMULATED TEST] ${item.title}'
              : '[TESTE SIMULADO] ${item.title}')
        : item.title;
    final subText = item.isSimulated
        ? (language == UiLanguage.enUS
              ? 'Simulated local notification'
              : 'Notificação local simulada')
        : labelNotificationType(item.type, language);

    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'showLocalNotification',
        <String, Object?>{
          'id': item.id,
          'title': displayTitle,
          'body': item.message,
          'subText': subText,
          'targetModule': item.targetModule.wire,
          if (item.targetId != null) 'targetId': item.targetId,
          'isSimulated': item.isSimulated,
          'playSound': true,
          'vibrate': true,
        },
      );
      if (raw == null) {
        return LocalNotificationDispatchResult(
          dispatched: false,
          reason: LocalDispatchReason.error,
          mutedByDevice: false,
          status: OsNotificationStatus.unsupported(),
        );
      }

      final dispatched = raw['dispatched'] as bool? ?? false;
      final reasonWire = raw['reason'] as String? ?? 'error';
      final mutedByDevice = raw['mutedByDevice'] as bool? ?? false;
      final statusMap = raw['status'] as Map<Object?, Object?>?;
      final status = statusMap != null
          ? OsNotificationStatus.fromMap(statusMap)
          : await getStatus();

      final reason = switch (reasonWire) {
        'dispatched' => LocalDispatchReason.dispatched,
        'permission_denied' => LocalDispatchReason.permissionDenied,
        'notifications_disabled' => LocalDispatchReason.notificationsDisabled,
        'channel_disabled' => LocalDispatchReason.channelDisabled,
        _ => LocalDispatchReason.error,
      };
      if (dispatched) {
        _dispatchedIds.add(item.id);
      }

      return LocalNotificationDispatchResult(
        dispatched: dispatched,
        reason: reason,
        mutedByDevice: mutedByDevice,
        status: status,
      );
    } on PlatformException {
      return LocalNotificationDispatchResult(
        dispatched: false,
        reason: LocalDispatchReason.error,
        mutedByDevice: false,
        status: await getStatus(),
      );
    } on MissingPluginException {
      return LocalNotificationDispatchResult(
        dispatched: false,
        reason: LocalDispatchReason.unsupported,
        mutedByDevice: false,
        status: OsNotificationStatus.unsupported(),
      );
    }
  }

  @override
  Future<NotificationTapPayload?> consumeInitialTap() async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'consumeInitialNotificationPayload',
      );
      if (raw == null) return null;
      return NotificationTapPayload.fromMap(raw);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    unawaited(_tapController.close());
  }
}

class OsNotificationStatusNotifier
    extends StateNotifier<AsyncValue<OsNotificationStatus>> {
  OsNotificationStatusNotifier(this._service)
    : super(const AsyncValue.loading()) {
    unawaited(refresh());
  }

  final VyronLocalNotificationsService _service;

  Future<OsNotificationStatus> refresh() async {
    final next = await _service.getStatus();
    if (mounted) {
      state = AsyncValue.data(next);
    }
    return next;
  }

  Future<OsNotificationStatus> requestPermission() async {
    final next = await _service.requestPermission();
    if (mounted) {
      state = AsyncValue.data(next);
    }
    return next;
  }

  void updateFromStatus(OsNotificationStatus next) {
    if (mounted) {
      state = AsyncValue.data(next);
    }
  }
}

final vyronLocalNotificationsProvider =
    Provider<VyronLocalNotificationsService>((ref) {
      final service = MethodChannelVyronLocalNotifications();
      ref.onDispose(service.dispose);
      return service;
    });

final vyronOsNotificationStatusProvider =
    StateNotifierProvider<
      OsNotificationStatusNotifier,
      AsyncValue<OsNotificationStatus>
    >((ref) {
      final service = ref.watch(vyronLocalNotificationsProvider);
      return OsNotificationStatusNotifier(service);
    });

final pendingNotificationTapProvider = StateProvider<NotificationTapPayload?>(
  (ref) => null,
);
