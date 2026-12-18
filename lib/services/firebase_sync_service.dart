import 'dart:async';
import 'dart:math';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';
import '../models/app_models.dart';

enum CloudSyncState { syncing, synced, error }

class FirebaseSyncService {
  static const String _prefSyncId = 'hw_firebase_sync_id';
  static const String _prefLocalChangeTs = 'hw_last_local_change_ts';
  static const String _prefLastSyncedTs = 'hw_last_synced_ts';

  final String clientInstanceId =
      'client-${_randomAlphaNum(8)}';

  String _syncId = '';
  String get syncId => _syncId;

  CloudSyncState _state = CloudSyncState.syncing;
  CloudSyncState get state => _state;

  String _statusMessage = 'กำลังเชื่อมต่อ...';
  String get statusMessage => _statusMessage;

  PresenceCounts _presenceCounts = const PresenceCounts();
  PresenceCounts get presenceCounts => _presenceCounts;

  FirebaseDatabase? _db;
  StreamSubscription<DatabaseEvent>? _userSub;
  StreamSubscription<DatabaseEvent>? _presenceSub;
  StreamSubscription<DatabaseEvent>? _connectedSub;

  bool _isApplyingRemote = false;
  bool _isPushingNow = false;
  bool _needsFollowUpPush = false;
  bool _hasPendingOfflinePush = false;
  int _lastLocalPushTs = 0;
  Timer? _pushDebounce;

  final VoidCallback onStateChanged;
  final Map<String, dynamic> Function() buildPayload;
  final Future<void> Function(Map<String, dynamic> payload) applyRemotePayload;

  FirebaseSyncService({
    required this.onStateChanged,
    required this.buildPayload,
    required this.applyRemotePayload,
  });

  static String _randomAlphaNum(int len) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final rnd = Random.secure();
    return List.generate(len, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _syncId = prefs.getString(_prefSyncId) ?? '';
    if (_syncId.length < 6) {
      _syncId = 'hw-${_randomAlphaNum(12)}';
      await prefs.setString(_prefSyncId, _syncId);
    }

    try {
      _db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: AppConstants.firebaseOptions.databaseURL,
      );
      _setupPresence();
      await connectAndSync();
    } catch (e) {
      _setState(CloudSyncState.error, 'เชื่อมต่อคลาวด์ไม่สำเร็จ: $e');
    }
  }

  void _setState(CloudSyncState newState, String msg) {
    _state = newState;
    _statusMessage = msg;
    onStateChanged();
  }

  void _setupPresence() {
    final db = _db;
    if (db == null) return;

    final myPresenceRef = db.ref('presence/$clientInstanceId');
    _connectedSub?.cancel();
    _connectedSub = db.ref('.info/connected').onValue.listen((event) {
      final connected = event.snapshot.value == true;
      if (connected) {
        myPresenceRef.onDisconnect().remove();
        myPresenceRef.set({
          'device': 'mobile',
          'onlineAt': ServerValue.timestamp,
        }).catchError((_) {});
        if (_hasPendingOfflinePush) {
          _hasPendingOfflinePush = false;
          pushImmediate();
        }
      }
    });

    _presenceSub?.cancel();
    _presenceSub = db.ref('presence').onValue.listen((event) {
      final val = event.snapshot.value;
      int total = 0;
      int pc = 0;
      int mobile = 0;
      int tablet = 0;

      if (val is Map) {
        for (final entry in val.values) {
          if (entry is Map) {
            total++;
            final dev = entry['device']?.toString() ?? 'pc';
            if (dev == 'tablet') {
              tablet++;
            } else if (dev == 'mobile') {
              mobile++;
            } else {
              pc++;
            }
          }
        }
      }

      if (total == 0) {
        total = 1;
        mobile = 1;
      }

      _presenceCounts = PresenceCounts(
        total: total,
        pc: pc,
        mobile: mobile,
        tablet: tablet,
      );
      onStateChanged();
    }, onError: (_) {});
  }

  Future<void> connectAndSync() async {
    final db = _db;
    if (db == null || _syncId.length < 6) return;

    _setState(CloudSyncState.syncing, 'กำลังซิงก์ข้อมูล...');
    try {
      final snap = await db.ref('users/$_syncId').get().timeout(
        const Duration(seconds: 10),
      );
      final prefs = await SharedPreferences.getInstance();
      final localChangeTs = prefs.getInt(_prefLocalChangeTs) ?? 0;
      final lastSyncedTs = prefs.getInt(_prefLastSyncedTs) ?? 0;
      final hasUnsyncedLocal = localChangeTs > lastSyncedTs;

      if (snap.exists &&
          snap.value is Map &&
          (snap.value as Map)['payload'] is Map) {
        final record = Map<String, dynamic>.from(snap.value as Map);
        final remotePayload = record['payload'] as Map;
        final remoteUpdatedAt =
            int.tryParse(record['updatedAt']?.toString() ?? '') ?? 0;

        if (hasUnsyncedLocal && localChangeTs > remoteUpdatedAt) {
          await pushImmediate();
        } else {
          _isApplyingRemote = true;
          try {
            await applyRemotePayload(_deepConvertMap(remotePayload));
            await _markSynced(
                remoteUpdatedAt > 0 ? remoteUpdatedAt : DateTime.now().millisecondsSinceEpoch);
          } finally {
            Future.delayed(const Duration(milliseconds: 200), () {
              _isApplyingRemote = false;
            });
          }
          _setState(CloudSyncState.synced, 'เชื่อมต่อคลาวด์แล้ว ✓');
        }
      } else {
        await pushImmediate();
      }

      _attachRealtimeListener();
    } catch (e) {
      final msg = e.toString().toLowerCase().contains('permission')
          ? 'ติดสิทธิ์ Rules ของ Firebase'
          : 'เชื่อมต่อไม่สำเร็จ (ใช้งานแบบออฟไลน์ได้)';
      _setState(CloudSyncState.error, msg);
    }
  }

  void _attachRealtimeListener() {
    final db = _db;
    if (db == null || _syncId.length < 6) return;

    _userSub?.cancel();
    _userSub = db.ref('users/$_syncId').onValue.listen((event) async {
      final val = event.snapshot.value;
      _setState(CloudSyncState.synced, 'เชื่อมต่อคลาวด์แล้ว ✓');
      if (val is! Map) return;
      final record = Map<String, dynamic>.from(val);
      final payload = record['payload'];
      if (payload is! Map) return;

      final updatedBy = record['updatedBy']?.toString() ?? '';
      final updatedAt = int.tryParse(record['updatedAt']?.toString() ?? '') ?? 0;
      if (updatedBy == clientInstanceId) return;
      if (updatedBy.isEmpty &&
          updatedAt > 0 &&
          (updatedAt - _lastLocalPushTs).abs() < 800) {
        return;
      }

      _isApplyingRemote = true;
      try {
        await applyRemotePayload(_deepConvertMap(payload));
        await _markSynced(
            updatedAt > 0 ? updatedAt : DateTime.now().millisecondsSinceEpoch);
      } finally {
        Future.delayed(const Duration(milliseconds: 200), () {
          _isApplyingRemote = false;
        });
      }
    }, onError: (e) {
      _setState(CloudSyncState.error, 'ไม่สามารถรับข้อมูลเรียลไทม์ได้');
    });
  }

  Future<void> markLocalChanged() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefLocalChangeTs, DateTime.now().millisecondsSinceEpoch);
  }

  Future<void> _markSynced(int ts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefLastSyncedTs, ts);
  }

  void queuePush() {
    if (_isApplyingRemote || _syncId.length < 6) return;
    _pushDebounce?.cancel();
    _pushDebounce = Timer(const Duration(milliseconds: 350), () {
      pushImmediate();
    });
  }

  Future<void> pushImmediate() async {
    if (_isApplyingRemote || _syncId.length < 6) return;
    final db = _db;
    if (db == null) return;

    if (_isPushingNow) {
      _needsFollowUpPush = true;
      return;
    }

    _isPushingNow = true;
    _setState(CloudSyncState.syncing, 'กำลังซิงก์...');
    try {
      final payload = buildPayload();
      _lastLocalPushTs = DateTime.now().millisecondsSinceEpoch;
      await db.ref('users/$_syncId').set({
        'payload': payload,
        'updatedAt': _lastLocalPushTs,
        'updatedBy': clientInstanceId,
      }).timeout(const Duration(seconds: 10));
      _hasPendingOfflinePush = false;
      await _markSynced(_lastLocalPushTs);
      _setState(CloudSyncState.synced, 'เชื่อมต่อคลาวด์แล้ว ✓');
    } catch (e) {
      final isPerm = e.toString().toLowerCase().contains('permission');
      if (!isPerm) _hasPendingOfflinePush = true;
      _setState(
        CloudSyncState.error,
        isPerm ? 'ติดสิทธิ์ Rules' : 'ซิงก์ไม่สำเร็จ (รอเชื่อมต่อ)',
      );
    } finally {
      _isPushingNow = false;
      if (_needsFollowUpPush) {
        _needsFollowUpPush = false;
        pushImmediate();
      }
    }
  }

  Future<String?> switchSyncId(String newIdRaw) async {
    final clean = newIdRaw.trim();
    if (clean.length < 6) {
      return 'รหัสซิงก์ต้องมีความยาวอย่างน้อย 6 ตัวอักษร';
    }
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(clean)) {
      return 'ใช้ได้เฉพาะตัวอักษรภาษาอังกฤษ ตัวเลข (-) และ (_)';
    }

    _syncId = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefSyncId, _syncId);

    final db = _db;
    if (db == null) return 'Firebase ยังไม่พร้อม';

    _setState(CloudSyncState.syncing, 'กำลังเชื่อมต่อรหัสใหม่...');
    try {
      final snap = await db.ref('users/$_syncId').get().timeout(
        const Duration(seconds: 10),
      );
      if (snap.exists && snap.value is Map) {
        final record = Map<String, dynamic>.from(snap.value as Map);
        final payload = record['payload'];
        if (payload is Map) {
          _isApplyingRemote = true;
          try {
            await applyRemotePayload(_deepConvertMap(payload));
            final updatedAt =
                int.tryParse(record['updatedAt']?.toString() ?? '') ??
                    DateTime.now().millisecondsSinceEpoch;
            await _markSynced(updatedAt);
          } finally {
            Future.delayed(const Duration(milliseconds: 200), () {
              _isApplyingRemote = false;
            });
          }
          _setState(CloudSyncState.synced, 'เชื่อมต่อคลาวด์แล้ว ✓');
        }
      } else {
        await pushImmediate();
      }
      _attachRealtimeListener();
      return null;
    } catch (e) {
      _setState(CloudSyncState.error, 'เปลี่ยนรหัสซิงก์ไม่สำเร็จ');
      return 'เปลี่ยนรหัสซิงก์ไม่สำเร็จ: $e';
    }
  }

  // Course Presets (presets/<code>)
  Future<bool> checkPresetExists(String code) async {
    final db = _db;
    if (db == null) throw Exception('Firebase ยังไม่พร้อม');
    final snap = await db.ref('presets/$code').get();
    return snap.exists;
  }

  Future<void> savePreset(String code, List<Map<String, dynamic>> coursesData) async {
    final db = _db;
    if (db == null) throw Exception('Firebase ยังไม่พร้อม');
    await db.ref('presets/$code').set({
      'courses': coursesData,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  List<String> _codeCandidates(String code) {
    final raw = code.trim();
    final set = <String>{
      raw,
      raw.toLowerCase(),
      raw.toUpperCase(),
      if (raw.length > 3)
        '${raw.substring(0, 3).toLowerCase()}${raw.substring(3)}',
      if (raw.length > 2)
        '${raw.substring(0, 2).toUpperCase()}${raw.substring(2)}',
    };
    return set.where((c) => c.length >= 5).toList();
  }

  Future<List<Map<String, dynamic>>?> loadPreset(String code) async {
    final db = _db;
    if (db == null) throw Exception('Firebase ยังไม่พร้อม');
    DataSnapshot? foundSnap;
    for (final candidate in _codeCandidates(code)) {
      final snap = await db.ref('presets/$candidate').get();
      if (snap.exists && snap.value is Map) {
        foundSnap = snap;
        break;
      }
    }
    if (foundSnap == null) return null;
    final map = Map<String, dynamic>.from(foundSnap.value as Map);
    final rawList = map['courses'];
    if (rawList is! List) return null;
    return rawList
        .whereType<Map>()
        .map((e) => _deepConvertMap(e))
        .toList();
  }

  // Homework Presets (hw_presets/<code>)
  Future<bool> checkHwPresetExists(String code) async {
    final db = _db;
    if (db == null) throw Exception('Firebase ยังไม่พร้อม');
    final snap = await db.ref('hw_presets/$code').get();
    return snap.exists;
  }

  Future<void> saveHwPreset(String code, List<Map<String, dynamic>> itemsData) async {
    final db = _db;
    if (db == null) throw Exception('Firebase ยังไม่พร้อม');
    await db.ref('hw_presets/$code').set({
      'items': itemsData,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Map<String, dynamic>>?> loadHwPreset(String code) async {
    final db = _db;
    if (db == null) throw Exception('Firebase ยังไม่พร้อม');
    DataSnapshot? foundSnap;
    for (final candidate in _codeCandidates(code)) {
      final snap = await db.ref('hw_presets/$candidate').get();
      if (snap.exists && snap.value is Map) {
        foundSnap = snap;
        break;
      }
    }
    if (foundSnap == null) return null;
    final map = Map<String, dynamic>.from(foundSnap.value as Map);
    final rawList = map['items'];
    if (rawList is! List) return null;
    return rawList
        .whereType<Map>()
        .map((e) => _deepConvertMap(e))
        .toList();
  }

  Map<String, dynamic> _deepConvertMap(Map raw) {
    final result = <String, dynamic>{};
    raw.forEach((key, value) {
      result[key.toString()] = _deepConvertValue(value);
    });
    return result;
  }

  dynamic _deepConvertValue(dynamic value) {
    if (value is Map) return _deepConvertMap(value);
    if (value is List) return value.map(_deepConvertValue).toList();
    return value;
  }

  void dispose() {
    _pushDebounce?.cancel();
    _userSub?.cancel();
    _presenceSub?.cancel();
    _connectedSub?.cancel();
  }
}
