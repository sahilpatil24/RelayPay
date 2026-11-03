import 'package:equatable/equatable.dart';

/// Mirrors the backend's user fields (see /api/auth/register, /api/users).
/// Password is never held here after registration/login — only the token.
class AppUser extends Equatable {
  final String name;
  final String email;
  final String mobile;
  final String upiId;

  const AppUser({
    required this.name,
    required this.email,
    required this.mobile,
    required this.upiId,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        name: json['name'] as String,
        email: json['email'] as String,
        mobile: json['mobile'] as String,
        upiId: json['upiId'] as String,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'mobile': mobile,
        'upiId': upiId,
      };

  @override
  List<Object?> get props => [upiId];
}

/// Local session: the logged-in user plus the auth token returned by /api/auth/login.
class Session extends Equatable {
  final AppUser user;
  final String token;

  const Session({required this.user, required this.token});

  factory Session.fromJson(Map<String, dynamic> json) => Session(
        user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
        token: json['token'] as String,
      );

  Map<String, dynamic> toJson() => {
        'user': user.toJson(),
        'token': token,
      };

  @override
  List<Object?> get props => [user, token];
}
