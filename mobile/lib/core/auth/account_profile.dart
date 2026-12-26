import 'package:flutter/foundation.dart';

/// 登入後的帳號顯示資料（名稱、Email），供「我的」頁帳號卡顯示。
///
/// 只放記憶體：token 才是登入的依據，名稱與 Email 取自登入提供者回傳的內容，
/// Apple 只有第一次授權才會給名稱，所以不要當成必有的資料。
@immutable
class AccountProfileData {
  const AccountProfileData({this.displayName, this.email});

  final String? displayName;
  final String? email;

  /// 帳號卡要顯示的名稱：優先名稱，其次 Email，都沒有回 null。
  String? get label {
    final name = displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final mail = email?.trim();
    if (mail != null && mail.isNotEmpty) return mail;
    return null;
  }
}

/// 目前登入帳號的顯示資料；登出後為 null。
class AccountProfile extends ValueNotifier<AccountProfileData?> {
  AccountProfile([super.value]);

  void clear() => value = null;
}
