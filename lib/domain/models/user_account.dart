class UserAccount {
  const UserAccount({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.createdAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String phone;
  final DateTime createdAt;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class UserSpendingStats {
  const UserSpendingStats({
    required this.totalOrders,
    required this.totalSpentVnd,
    required this.totalSavedVnd,
  });

  static const empty = UserSpendingStats(
    totalOrders: 0,
    totalSpentVnd: 0,
    totalSavedVnd: 0,
  );

  final int totalOrders;
  final int totalSpentVnd;
  final int totalSavedVnd;
}

class AuthResult {
  const AuthResult.success(this.user) : errorMessage = null;
  const AuthResult.failure(this.errorMessage) : user = null;

  final UserAccount? user;
  final String? errorMessage;

  bool get isSuccess => user != null;
}

