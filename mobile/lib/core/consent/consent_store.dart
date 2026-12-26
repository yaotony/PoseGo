import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 同意用途。[code] 是存檔與日後 API 用的代碼，不要隨意改名。
///
/// 代碼對應 docs/THREAT_MODEL.md §6 的 `purpose`；`on_device_live_coach` 是裝置端
/// 用途，只存本機，不會送到伺服器。
enum ConsentPurpose {
  /// 裝置端姿勢辨識（MediaPipe）。預設開啟，可撤回。
  onDeviceLiveCoach('on_device_live_coach', defaultGranted: true),

  /// 雲端照片分析。預設關閉；目前沒有對應功能，只記錄使用者的選擇。
  cloudPhotoAnalysis('cloud_photo_critique', defaultGranted: false);

  const ConsentPurpose(this.code, {required this.defaultGranted});

  final String code;

  /// 使用者還沒做過任何選擇時的狀態。
  final bool defaultGranted;
}

/// 目前的隱私政策版本。條款有實質變更時更新，並記在每筆同意紀錄上。
const consentPolicyVersion = '2026-12-25';

/// 一次同意或撤回的決定。
@immutable
class ConsentRecord {
  const ConsentRecord({
    required this.purpose,
    required this.granted,
    required this.policyVersion,
    required this.recordedAt,
  });

  final ConsentPurpose purpose;

  /// true 為同意，false 為撤回或明確拒絕。
  final bool granted;

  /// 做決定時的隱私政策版本。
  final String policyVersion;

  /// 做決定的時間（本機時鐘；伺服器端以收到時間為準，見 THREAT_MODEL §6.2）。
  final DateTime recordedAt;

  Map<String, Object?> toJson() => {
    'purpose': purpose.code,
    'granted': granted,
    'policyVersion': policyVersion,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
  };

  /// 解析失敗（格式不對、缺欄位）時回傳 null，視為沒有紀錄。
  static ConsentRecord? tryParse(ConsentPurpose purpose, String? source) {
    if (source == null) return null;
    try {
      final map = jsonDecode(source) as Map<String, dynamic>;
      return ConsentRecord(
        purpose: purpose,
        granted: map['granted'] as bool,
        policyVersion: map['policyVersion'] as String,
        recordedAt: DateTime.parse(map['recordedAt'] as String),
      );
    } on Object {
      return null;
    }
  }
}

/// 同意狀態的存取介面。
///
/// 畫面與功能只依賴這個介面：本機實作存在 shared_preferences；#40 接上 API 後，
/// 另做一個把紀錄同步到伺服器的實作即可，不必改畫面。
abstract class ConsentStore implements Listenable {
  /// 該用途的最近一次決定；使用者從未做過選擇時為 null。
  ConsentRecord? recordOf(ConsentPurpose purpose);

  /// 目前是否同意。沒有紀錄時用 [ConsentPurpose.defaultGranted]；
  /// 紀錄的政策版本與 [consentPolicyVersion] 不同時，只有「撤回」仍然有效，
  /// 「同意」要重新取得（回到預設值）。
  bool isGranted(ConsentPurpose purpose);

  /// 記錄同意或撤回，並立即通知監聽者。
  void setGranted(ConsentPurpose purpose, bool granted);
}

/// 只存在記憶體的實作（測試與沒有本機儲存時使用）。
class InMemoryConsentStore extends ChangeNotifier implements ConsentStore {
  InMemoryConsentStore({
    Iterable<ConsentRecord> records = const [],
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    for (final record in records) {
      _records[record.purpose] = record;
    }
  }

  final DateTime Function() _clock;
  final _records = <ConsentPurpose, ConsentRecord>{};

  @override
  ConsentRecord? recordOf(ConsentPurpose purpose) => _records[purpose];

  @override
  bool isGranted(ConsentPurpose purpose) {
    final record = _records[purpose];
    if (record == null) return purpose.defaultGranted;
    if (record.granted && record.policyVersion != consentPolicyVersion) {
      return purpose.defaultGranted;
    }
    return record.granted;
  }

  @override
  void setGranted(ConsentPurpose purpose, bool granted) {
    final record = ConsentRecord(
      purpose: purpose,
      granted: granted,
      policyVersion: consentPolicyVersion,
      recordedAt: _clock(),
    );
    _records[purpose] = record;
    persist(record);
    notifyListeners();
  }

  /// 決定變動後的掛鉤，持久化實作在這裡寫入。
  @protected
  void persist(ConsentRecord record) {}
}

/// 用 shared_preferences 存在本機的實作。
///
/// 啟動時先 `await SharedPreferences.getInstance()` 取得實例（見 `main.dart`），
/// 讀取同步；寫入不等結果，失敗時記憶體的狀態仍是準的。
class SharedPrefsConsentStore extends InMemoryConsentStore {
  SharedPrefsConsentStore(this._prefs, {super.clock})
    : super(
        records: [
          for (final purpose in ConsentPurpose.values)
            ?ConsentRecord.tryParse(purpose, _prefs.getString(keyFor(purpose))),
        ],
      );

  static String keyFor(ConsentPurpose purpose) =>
      'posego.consent.${purpose.code}';

  final SharedPreferences _prefs;

  @override
  void persist(ConsentRecord record) {
    _prefs.setString(keyFor(record.purpose), jsonEncode(record.toJson()));
  }
}
