import 'package:asisten_pribadi/core/config/env_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EnvConfig', () {
    test('rejects placeholders and empty values', () {
      const cfg = EnvConfig(
        supabaseUrl: 'https://your-project-id.supabase.co',
        supabaseAnonKey: 'your-supabase-public-anon-key',
        vercelApiUrl: 'https://your-deployment.vercel.app',
      );
      expect(cfg.isSupabaseConfigured, isFalse);
      expect(cfg.isApiConfigured, isFalse);
      expect(cfg.isFullyConfigured, isFalse);
      expect(cfg.issues, hasLength(3));
    });

    test(
      'accepts valid HTTPS production config and localhost HTTP API for dev',
      () {
        const cfg = EnvConfig(
          supabaseUrl: 'https://abcdefg.supabase.co/',
          supabaseAnonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.example',
          vercelApiUrl: 'http://localhost:5173/',
        );
        expect(cfg.isSupabaseConfigured, isTrue);
        expect(cfg.isApiConfigured, isTrue);
        expect(cfg.isFullyConfigured, isTrue);
        expect(cfg.issues, isEmpty);
      },
    );

    test('rejects non-HTTPS remote Supabase URLs', () {
      const cfg = EnvConfig(
        supabaseUrl: 'http://abcdefg.supabase.co',
        supabaseAnonKey: 'valid-anon-key',
        vercelApiUrl: 'https://asisten-hub.vercel.app',
      );
      expect(cfg.isSupabaseConfigured, isFalse);
      expect(cfg.isApiConfigured, isTrue);
      expect(cfg.isCompletelyEmpty, isFalse);
    });

    test('detects completely empty build-time env configuration', () {
      const cfg = EnvConfig(
        supabaseUrl: '',
        supabaseAnonKey: '',
        vercelApiUrl: '',
      );
      expect(cfg.isCompletelyEmpty, isTrue);
      expect(cfg.isFullyConfigured, isFalse);
    });
  });
}
