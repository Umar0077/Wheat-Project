import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

class AppUser {
  final int id;
  final String name;
  final String email;
  const AppUser({required this.id, required this.name, required this.email});
}

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);
  @override
  String toString() => message;
}

/// Local (offline) account system: SQLite + salted, iterated SHA-256 hashes.
/// Passwords are never stored in plain text.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _sessionKey = 'session_user_id';
  Database? _db;
  AppUser? currentUser;

  Future<Database> _open() async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'wheatguard_users.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) => db.execute(
        'CREATE TABLE users('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'name TEXT NOT NULL, '
        'email TEXT NOT NULL UNIQUE, '
        'salt TEXT NOT NULL, '
        'password_hash TEXT NOT NULL, '
        'created_at TEXT NOT NULL)',
      ),
    );
    final existing = await _db!.query(
      'users',
      where: 'email = ?',
      whereArgs: ['demo@wheatguard.com'],
    );
    if (existing.isEmpty) {
      final salt = _newSalt();
      await _db!.insert('users', {
        'name': 'Demo Farmer',
        'email': 'demo@wheatguard.com',
        'salt': salt,
        'password_hash': _hash('Demo@123', salt),
        'created_at': DateTime.now().toIso8601String(),
      });
    }
    return _db!;
  }

  String _newSalt() {
    final rng = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => rng.nextInt(256)));
  }

  String _hash(String password, String salt) {
    List<int> digest = sha256.convert(utf8.encode('$salt:$password')).bytes;
    final saltBytes = utf8.encode(salt);
    for (var i = 0; i < 5000; i++) {
      digest = sha256.convert([...digest, ...saltBytes]).bytes;
    }
    return base64Encode(digest);
  }

  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    if (name.trim().length < 2 ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim()) ||
        password.length < 8 ||
        !RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      throw const AuthException(
        'Enter a name, valid email and password with at least 8 characters, a letter and a number.',
      );
    }
    final db = await _open();
    final mail = email.trim().toLowerCase();

    final existing = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [mail],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw const AuthException('An account with this email already exists.');
    }

    final salt = _newSalt();
    final id = await db.insert('users', {
      'name': name.trim(),
      'email': mail,
      'salt': salt,
      'password_hash': _hash(password, salt),
      'created_at': DateTime.now().toIso8601String(),
    });

    final user = AppUser(id: id, name: name.trim(), email: mail);
    await _saveSession(user);
    return user;
  }

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final db = await _open();
    final mail = email.trim().toLowerCase();
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [mail],
      limit: 1,
    );

    if (rows.isEmpty) {
      throw const AuthException('Incorrect email or password.');
    }
    final row = rows.first;
    final expected = row['password_hash'] as String;
    if (_hash(password, row['salt'] as String) != expected) {
      throw const AuthException('Incorrect email or password.');
    }

    final user = AppUser(
      id: row['id'] as int,
      name: row['name'] as String,
      email: row['email'] as String,
    );
    await _saveSession(user);
    return user;
  }

  Future<AppUser?> restoreSession() async {
    await _open();
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getInt(_sessionKey);
    if (id == null) return null;

    final db = await _open();
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      await prefs.remove(_sessionKey);
      return null;
    }
    final row = rows.first;
    currentUser = AppUser(
      id: row['id'] as int,
      name: row['name'] as String,
      email: row['email'] as String,
    );
    return currentUser;
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    currentUser = null;
  }

  Future<void> _saveSession(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_sessionKey, user.id);
    currentUser = user;
  }
}
