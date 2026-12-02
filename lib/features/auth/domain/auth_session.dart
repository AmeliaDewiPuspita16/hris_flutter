import 'auth_user.dart';

/// Sesi yang sedang aktif: token akses beserta pemiliknya.
class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    this.tokenType = 'Bearer',
  });

  final String token;

  /// Diambil dari `token_type` respons login, dipakai apa adanya saat
  /// menyusun header Authorization.
  final String tokenType;

  final AuthUser user;

  /// Kebalikan dari [fromJson], bentuknya sama dengan objek `data` milik
  /// server sehingga bisa dibaca ulang oleh [fromJson].
  Map<String, dynamic> toJson() {
    return {
      'access_token': token,
      'token_type': tokenType,
      'user': user.toJson(),
    };
  }

  /// Memetakan objek `data` dari respons login.
  ///
  /// Melempar [FormatException] bila token atau user tidak ada — tanpa
  /// keduanya sesi tidak berarti apa-apa, dan lebih baik gagal keras di sini
  /// daripada menyimpan sesi cacat.
  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final token = json['access_token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Respons login tidak memuat access_token');
    }

    var user = json['user'];
    if (user is! Map<String, dynamic>) {
      throw const FormatException('Respons login tidak memuat data user');
    }

    // Cover boleh dikirim di dalam `user` maupun sejajar dengannya.
    if (user['cover'] == null && json['cover'] is Map) {
      user = {...user, 'cover': json['cover']};
    }

    // Sama dengan cover: `is_exe` boleh di dalam `user` maupun sejajar.
    if (!user.containsKey('is_exe') && json.containsKey('is_exe')) {
      user = {...user, 'is_exe': json['is_exe']};
    }

    final tokenType = json['token_type'];

    return AuthSession(
      token: token,
      tokenType: tokenType is String && tokenType.isNotEmpty
          ? tokenType
          : 'Bearer',
      user: AuthUser.fromJson(user),
    );
  }
}
