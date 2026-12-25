/// A signed-in account. The role is set on the server, never by the app.
class AppUser {
  final String id;
  final String email;
  final String? displayName;
  final String role;

  const AppUser({
    required this.id,
    required this.email,
    this.displayName,
    this.role = 'citizen',
  });

  factory AppUser.fromFirestore(Map<String, dynamic> data, String docId) =>
      AppUser(
        id: docId,
        email: data['email'] as String? ?? '',
        displayName: data['displayName'] as String?,
        role: data['role'] as String? ?? 'citizen',
      );

  /// Authorities can publish alerts to everyone.
  bool get isAuthority => role == 'authority' || role == 'admin';
}
