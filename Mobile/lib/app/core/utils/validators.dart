/// PRD 4.1.1 password rule: 8+ characters, at least one number and one special character.
String? passwordError(String password) {
  if (password.length < 8) return 'Password must be at least 8 characters';
  if (!RegExp(r'\d').hasMatch(password)) return 'Password must contain a number';
  if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
    return 'Password must contain a special character';
  }
  return null;
}
