import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 同意用途。[code] 是存檔與 API 用的代碼，不要隨意改名。
///
/// 代碼對應 docs/THREAT_MODEL.md §6 的 `purpose`；`on_device_live_coach` 是裝置端
/// 用途，只存本機，不會送到伺服器（[syncsToServer] 為 false）。
enum ConsentPurpose {
  /// 裝置端姿勢辨識（MediaPipe）。預設關閉：首次進拍攝畫面前先取得同意（#60）。
  onDeviceLiveCoach(
    'on_device_live_coach',
    defaultGranted: false,
    syncsToServer: false,
  ),

  /// 雲端照片分析。預設關閉；目前沒有對應功能，只記錄使用者的選擇。
  cloudPhotoAnalysis(
    'cloud_photo_critique',
    defaultGranted: false,
    syncsToServer: true,
  ),

  /// 照片寫入拍攝位置（GPS 進 EXIF，#87）。預設關閉；只存在照片檔裡，不上傳。
  photoLocation('photo_location', defaultGranted: false, syncsToServer: false);

  const ConsentPurpose(
    this.code, {
    required this.defaultGranted,
    required this.syncsToServer,
  });

  final String code;

  /// 使用者還沒做過任何選擇時的狀態。
  final bool defaultGranted;

  /// 登入後是否把決定寫到伺服器（`/api/v1/consents`）。
  final bool syncsToServer;
}

/// 目前的隱私政策版本。條款有實質變更時更新，並記在每筆同意紀錄上。
const consentPolicyVersion = '2026-12-25';

/// 做決定時顯示給使用者的說明：語系與全文的 SHA-256，伺服器存成舉證（THREAT_MODEL §6.2）。
@immutable
class ConsentNotice {
  const ConsentNotice({required this.locale, required this.textSha256});

  /// 由畫面上實際顯示的文字建立。
  factory ConsentNotice.fromText({
    required String locale,
    required String text,
  }) => ConsentNotice(
    locale: locale,
    textSha256: sha256.convert(utf8.encode(text)).toString(),
  );

  /// BCP 47 語系標籤，例如 `zh-Hant-TW`。
  final String locale;

  /// 小寫十六進位的 SHA-256。
  final String textSha256;
}

/// 決定是在哪裡做的。
///
/// 「我的」頁的撤回，之後進拍攝畫面要再詢問；在同意畫面按「不同意」則視為
/// 已回答，不再重複詢問（直到政策版本更新）。
enum ConsentSource {
  /// 首次使用前的同意畫面。
  prompt,

  /// 「我的」頁的開關。舊版（#37）寫入的紀錄沒有這個欄位，一律視為此值。
  settings,
}

/// 一次同意或撤回的決定。
@immutable
class ConsentRecord {
  const ConsentRecord({
    required this.purpose,
    required this.granted,
    required this.policyVersion,
    required this.recordedAt,
    this.notice,
    this.source = ConsentSource.settings,
  });

  final ConsentPurpose purpose;

  /// true 為同意，false 為撤回或明確拒絕。
  final bool granted;

  /// 做決定時的隱私政策版本。
  final String policyVersion;

  /// 做決定的時間（本機時鐘；伺服器端以收到時間為準，見 THREAT_MODEL §6.2）。
  final DateTime recordedAt;

  /// 做決定時顯示的說明；舊紀錄或不是從畫面操作的決定沒有。
  final ConsentNotice? notice;

  /// 這筆決定是在同意畫面還是「我的」頁做的。
  final ConsentSource source;

  Map<String, Object?> toJson() => {
    'purpose': purpose.code,
    'granted': granted,
    'policyVersion': policyVersion,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
    if (notice case final notice?) ...{
      'policyLocale': notice.locale,
      'policyTextSha256': notice.textSha256,
    },
    'source': source.name,
  };

  /// 解析失敗（格式不對、缺欄位）時回傳 null，視為沒有紀錄。
  static ConsentRecord? tryParse(ConsentPurpose purpose, String? source) {
    if (source == null) return null;
    try {
      final map = jsonDecode(source) as Map<String, dynamic>;
      final locale = map['policyLocale'] as String?;
      final sha = map['policyTextSha256'] as String?;
      return ConsentRecord(
        purpose: purpose,
        granted: map['granted'] as bool,
        policyVersion: map['policyVersion'] as String,
        recordedAt: DateTime.parse(map['recordedAt'] as String),
        notice: locale != null && sha != null
            ? ConsentNotice(locale: locale, textSha256: sha)
            : null,
        source: map['source'] == ConsentSource.prompt.name
            ? ConsentSource.prompt
            : ConsentSource.settings,
      );
    } on Object {
      return null;
    }
  }
}

/// 同意狀態的存取介面。
///
/// 畫面與功能只依賴這個介面：本機實作存在 shared_preferences；登入後由
/// `SyncedConsentStore` 包一層，把決定同步到伺服器，畫面不用改。
abstract class ConsentStore implements Listenable {
  /// 該用途的最近一次決定；使用者從未做過選擇時為 null。
  ConsentRecord? recordOf(ConsentPurpose purpose);

  /// 目前是否同意。沒有紀錄時用 [ConsentPurpose.defaultGranted]；
  /// 紀錄的政策版本與 [consentPolicyVersion] 不同時，只有「撤回」仍然有效，
  /// 「同意」要重新取得（回到預設值）。
  bool isGranted(ConsentPurpose purpose);

  /// 是否要（重新）顯示同意畫面：沒有紀錄、紀錄的政策版本過期，或使用者在
  /// 「我的」頁撤回過。在同意畫面按「不同意」不算，不會重複詢問。
  bool needsPrompt(ConsentPurpose purpose);

  /// 記錄同意或撤回，並立即通知監聽者。[notice] 是畫面上顯示給使用者的說明，
  /// [source] 為做決定的地方。
  void setGranted(
    ConsentPurpose purpose,
    bool granted, {
    ConsentNotice? notice,
    ConsentSource source = ConsentSource.settings,
  });

  /// 清除這支手機上所有的同意紀錄（回到預設值），用於刪除帳號。不會寫到伺服器。
  void clear();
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
  bool needsPrompt(ConsentPurpose purpose) {
    final record = _records[purpose];
    if (record == null) return true;
    if (record.policyVersion != consentPolicyVersion) return true;
    return !record.granted && record.source == ConsentSource.settings;
  }

  @override
  void setGranted(
    ConsentPurpose purpose,
    bool granted, {
    ConsentNotice? notice,
    ConsentSource source = ConsentSource.settings,
  }) {
    final record = ConsentRecord(
      purpose: purpose,
      granted: granted,
      policyVersion: consentPolicyVersion,
      recordedAt: _clock(),
      notice: notice,
      source: source,
    );
    _records[purpose] = record;
    persist(record);
    notifyListeners();
  }

  @override
  void clear() {
    if (_records.isEmpty) return;
    final purposes = _records.keys.toList();
    _records.clear();
    purposes.forEach(erase);
    notifyListeners();
  }

  /// 決定變動後的掛鉤，持久化實作在這裡寫入。
  @protected
  void persist(ConsentRecord record) {}

  /// 紀錄被清除後的掛鉤，持久化實作在這裡刪除。
  @protected
  void erase(ConsentPurpose purpose) {}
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

  @override
  void erase(ConsentPurpose purpose) {
    _prefs.remove(keyFor(purpose));
  }
}
