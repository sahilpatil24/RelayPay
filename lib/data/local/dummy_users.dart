import '../../domain/entities/app_user.dart';

/// Temporary offline demo accounts, since backend /api/auth/register isn't
/// wired up yet. Login checks this list first (no network call at all for
/// these); the Users tab falls back to this list if the real /api/users
/// call fails. Remove this file once the real backend auth endpoints exist
/// — search for `DummyUsers` to find every place it's wired in.
class DummyUsers {
  DummyUsers._();

  /// Same password for every demo account, as requested.
  static const String sharedPassword = 'demo1234';

  static const List<AppUser> all = [
    AppUser(name: 'Alice', email: 'alice@demo.com', mobile: '9000000001', upiId: 'alice@demo'),
    AppUser(name: 'Bob', email: 'bob@demo.com', mobile: '9000000002', upiId: 'bob@demo'),
    AppUser(name: 'Carol', email: 'carol@demo.com', mobile: '9000000003', upiId: 'carol@demo'),
    AppUser(name: 'Dave', email: 'dave@demo.com', mobile: '9000000004', upiId: 'dave@demo'),
    AppUser(name: 'Eve', email: 'eve@demo.com', mobile: '9000000005', upiId: 'eve@demo'),
  ];

  static AppUser? findByUpiId(String upiId) {
    for (final user in all) {
      if (user.upiId == upiId) return user;
    }
    return null;
  }

  static bool matches({required String upiId, required String password}) {
    return findByUpiId(upiId) != null && password == sharedPassword;
  }

  static List<AppUser> search(String query) {
    if (query.trim().isEmpty) return all;
    final q = query.trim().toLowerCase();
    return all
        .where((u) =>
    u.name.toLowerCase().contains(q) ||
        u.email.toLowerCase().contains(q) ||
        u.mobile.contains(q) ||
        u.upiId.toLowerCase().contains(q))
        .toList();
  }
}