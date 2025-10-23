import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  static final SupabaseClient _client = Supabase.instance.client;

  // Obtener el usuario actual
  static User? get currentUser => _client.auth.currentUser;

  // Stream para escuchar cambios en el estado de autenticación
  static Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  // Verificar si el usuario está autenticado
  static bool get isAuthenticated => currentUser != null;

  // Iniciar sesión con email y contraseña
  static Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Registrar nuevo usuario
  static Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email,
        password: password,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Cerrar sesión
  static Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      rethrow;
    }
  }

  // Obtener el token de acceso actual
  static String? get accessToken => _client.auth.currentSession?.accessToken;

  // Obtener información del usuario
  static Map<String, dynamic>? get userMetadata => currentUser?.userMetadata;

  // Verificar si el email está confirmado
  static bool get isEmailConfirmed => currentUser?.emailConfirmedAt != null;

  // Refrescar la sesión
  static Future<AuthResponse> refreshSession() async {
    try {
      final response = await _client.auth.refreshSession();
      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Obtener la sesión actual
  static Session? get currentSession => _client.auth.currentSession;
}