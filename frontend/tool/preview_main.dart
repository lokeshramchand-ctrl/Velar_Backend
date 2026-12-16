import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velar/core/network/api_client.dart';
import 'package:velar/core/providers/core_providers.dart';
import 'package:velar/core/providers/settings_providers.dart';
import 'package:velar/core/routing/app_router.dart';
import 'package:velar/core/storage/token_storage.dart';
import 'package:velar/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final flags = Uri.base.queryParameters;
  final prefs = await SharedPreferences.getInstance();
  final theme = flags['theme'];
  if (theme != null) await prefs.setString('velar.theme_mode', theme);
  final tokens = _MemoryTokenStorage(flags['signedOut'] != '1');
  final adapter = _SampleData(empty: flags['empty'] == '1');

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      tokenStorageProvider.overrideWithValue(tokens),
      apiClientProvider.overrideWith((ref) {
        final client = ApiClient(baseUrl: 'https://preview.invalid/', tokenStorage: tokens, onSessionExpired: () async {});
        client.dio.httpClientAdapter = adapter;
        return client;
      }),
    ],
  );
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const _PhoneFrame(child: VelarApp()),
    ),
  );
  final go = flags['go'];
  if (go != null) Future<void>.delayed(const Duration(seconds: 3), () => container.read(appRouterProvider).go(go));
}

class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child});
  final Widget child;

  static const _size = Size(390, 844);

  @override
  Widget build(BuildContext context) {
    final outer = MediaQuery.of(context);
    return ColoredBox(
      color: const Color(0xFF2A2D35),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: FittedBox(
            child: ClipRect(
              child: SizedBox.fromSize(
                size: _size,
                child: MediaQuery(
                  data: outer.copyWith(
                    size: _size,
                    padding: const EdgeInsets.only(top: 44, bottom: 24),
                    viewPadding: const EdgeInsets.only(top: 44, bottom: 24),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MemoryTokenStorage extends TokenStorage {
  _MemoryTokenStorage(this._signedIn);
  bool _signedIn;

  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async => _signedIn = true;
  @override
  Future<String?> readAccessToken() async => _signedIn ? 'preview' : null;
  @override
  Future<String?> readRefreshToken() async => _signedIn ? 'preview' : null;
  @override
  Future<void> clear() async => _signedIn = false;
}

class _SampleData implements HttpClientAdapter {
  _SampleData({required this.empty});
  final bool empty;

  static final _now = DateTime(2026, 12, 8);
  static String _d(DateTime d) => d.toIso8601String();

  Map<String, dynamic> _statement(String id, DateTime start, DateTime end, int count) => {
    'id': id,
    'original_filename': 'GPay_${start.month}_${start.year}.pdf',
    'file_size_bytes': 284211,
    'page_count': 6,
    'period_start': _d(start),
    'period_end': _d(end),
    'transaction_count': count,
    'computed_sent_amount': id == 's2' ? 80634.0 : 71764.0,
    'computed_received_amount': 112500.0,
    'reconciliation_ok': true,
    'processing_status': 'COMPLETED',
    'analytics_version': '2',
    'uploaded_at': _d(end.add(const Duration(days: 2))),
  };

  late final _statements = empty
      ? <Map<String, dynamic>>[]
      : [_statement('s2', DateTime(2026, 11, 1), DateTime(2026, 11, 30), 142), _statement('s1', DateTime(2026, 10, 1), DateTime(2026, 10, 31), 128)];

  Map<String, dynamic> _analytics(String id, double scale) => {
    'statement_id': id,
    'total_spend': 80634 * scale,
    'total_income': 112500.0,
    'net': 112500 - 80634 * scale,
    'average_transaction_value': 568 * scale,
    'transaction_count': 142,
    'failed_transaction_count': 2,
    'category_breakdown': [
      for (final (c, a, n) in [
        ('Bills', 24800.0, 9),
        ('Food', 18240.0, 46),
        ('Shopping', 14310.0, 17),
        ('Travel', 9870.0, 12),
        ('Subscription', 4196.0, 6),
        ('Friends', 3600.0, 8),
        ('Healthcare', 2840.0, 3),
        ('Uncategorized', 2778.0, 11),
        ('Income', 112500.0, 2),
      ])
        {'category': c, 'total_amount': a * (c == 'Income' ? 1 : scale), 'count': n},
    ],
    'top_merchants': [
      for (final (m, a, n) in [('Swiggy', 9420.0, 21), ('Amazon', 8930.0, 7), ('BESCOM', 6120.0, 1), ('Uber', 5480.0, 11), ('Zepto', 4210.0, 14)])
        {'merchant': m, 'total_amount': a * scale, 'count': n},
    ],
    'daily_trend': [
      for (var i = 0; i < 30; i++) {'date': _d(DateTime(2026, 11, i + 1)), 'total_amount': (1200 + (i * 937 % 4100)) * scale, 'count': 3 + i % 5},
    ],
    'recurring_payments': [
      {'merchant': 'Netflix', 'estimated_monthly_cost': 649.0, 'periodicity_score': 0.96, 'occurrences': 6},
      {'merchant': 'Spotify', 'estimated_monthly_cost': 119.0, 'periodicity_score': 0.94, 'occurrences': 6},
      {'merchant': 'Airtel Postpaid', 'estimated_monthly_cost': 999.0, 'periodicity_score': 0.88, 'occurrences': 5},
      {'merchant': 'Cult.fit', 'estimated_monthly_cost': 2429.0, 'periodicity_score': 0.71, 'occurrences': 3},
    ],
    'generated_at': _d(_now),
  };

  List<Map<String, dynamic>> _transactions(String statementId, String? category) {
    const rows = [
      ('Swiggy', 'Food', 486.0, 'DEBIT', 'SUCCESS'),
      ('Salary - Acme Labs', 'Income', 110000.0, 'CREDIT', 'SUCCESS'),
      ('Amazon', 'Shopping', 2499.0, 'DEBIT', 'SUCCESS'),
      ('BESCOM', 'Bills', 6120.0, 'DEBIT', 'SUCCESS'),
      ('Uber', 'Travel', 312.0, 'DEBIT', 'SUCCESS'),
      ('Rahul Sharma', 'Friends', 1500.0, 'DEBIT', 'SUCCESS'),
      ('Zepto', 'Food', 734.0, 'DEBIT', 'FAILED'),
      ('Netflix', 'Subscription', 649.0, 'DEBIT', 'SUCCESS'),
      ('Apollo Pharmacy', 'Healthcare', 1180.0, 'DEBIT', 'SUCCESS'),
      ('UPI-9823XXXX@ybl', 'Uncategorized', 420.0, 'DEBIT', 'SUCCESS'),
      ('Blue Tokai', 'Food', 380.0, 'DEBIT', 'SUCCESS'),
      ('Refund - Myntra', 'Shopping', 1299.0, 'CREDIT', 'SUCCESS'),
    ];
    return [
      for (final (i, r) in rows.indexed)
        if (category == null || r.$2 == category)
          {
            'id': 't$i',
            'statement_id': statementId,
            'timestamp': _d(DateTime(2026, 11, 29 - i * 2, 21 - i, 14)),
            'merchant': r.$1,
            'category': r.$2,
            'amount': r.$3,
            'transaction_type': r.$4,
            'status': r.$5,
            'counterparty_raw': r.$1.toUpperCase(),
            'reference_number': '43${i}918273${i}5',
            'bank': 'HDFC Bank',
            'account_last4': '4821',
            'payment_method': 'UPI',
            'categorization_confidence': i == 9 ? 0.31 : 0.92,
          },
    ];
  }

  Map<String, dynamic> _page(List<Map<String, dynamic>> items) => {'items': items, 'page': 1, 'page_size': 20, 'total': items.length, 'total_pages': 1};

  (int, Object?) _route(RequestOptions o) {
    final p = o.uri.path;
    final q = o.uri.queryParameters;
    final segs = p.split('/').where((s) => s.isNotEmpty).toList();
    switch ((o.method, p)) {
      case ('POST', '/auth/login'):
        return (200, {'access_token': 'preview', 'refresh_token': 'preview', 'token_type': 'bearer'});
      case ('POST', '/auth/logout'):
        return (204, null);
      case ('GET', '/users/me'):
        return (200, {'id': '64b7f0c2a1', 'email': 'aanya@example.com', 'full_name': 'Aanya Rao', 'is_active': true, 'created_at': _d(DateTime(2026, 3, 2))});
      case ('GET', '/statements'):
        return (200, _page(_statements));
      case ('GET', '/v1/analytics/subscriptions'):
        return (
          200,
          {
            'active_subscriptions': 4,
            'total_monthly_burn': 4196.0,
            'details': [
              {'merchant': 'Cult.fit', 'estimated_monthly_cost': 2429.0, 'periodicity_score': 0.71, 'last_billed': _d(DateTime(2026, 11, 4))},
              {'merchant': 'Airtel Postpaid', 'estimated_monthly_cost': 999.0, 'periodicity_score': 0.88, 'last_billed': _d(DateTime(2026, 11, 12))},
              {'merchant': 'Netflix', 'estimated_monthly_cost': 649.0, 'periodicity_score': 0.96, 'last_billed': _d(DateTime(2026, 11, 18))},
              {'merchant': 'Spotify', 'estimated_monthly_cost': 119.0, 'periodicity_score': 0.94, 'last_billed': _d(DateTime(2026, 11, 21))},
            ],
          },
        );
      case ('GET', '/v1/analytics/trends/mom'):
        return (200, {'current_spend': 80634.0, 'previous_spend': 72110.0, 'mom_growth_percentage': 11.8, 'trend': 'up'});
      case ('GET', '/v1/analytics/patterns/categories'):
        return (
          200,
          [
            {'category': 'Bills', 'total_amount': 24800.0, 'count': 9},
            {'category': 'Food', 'total_amount': 18240.0, 'count': 46},
            {'category': 'Shopping', 'total_amount': 14310.0, 'count': 17},
            {'category': 'Travel', 'total_amount': 9870.0, 'count': 12},
          ],
        );
      case ('GET', '/v1/analytics/patterns/merchants'):
        return (
          200,
          [
            {'merchant': 'Swiggy', 'visits': 21, 'spent': 9420.0},
            {'merchant': 'Zepto', 'visits': 14, 'spent': 4210.0},
            {'merchant': 'Uber', 'visits': 11, 'spent': 5480.0},
            {'merchant': 'Amazon', 'visits': 7, 'spent': 8930.0},
          ],
        );
      case ('POST', '/v1/explain'):
        return (
          200,
          {'explanation': 'You pay Swiggy about 5 times a week, mostly between 8 and 10 pm. This order is close to your usual ₹450.', 'confidence': 0.86},
        );
    }
    if (segs.length >= 2 && segs[0] == 'statements') {
      final id = segs[1];
      final scale = id == 's1' ? 0.89 : 1.0;
      final rest = segs.length > 2 ? segs[2] : null;
      return switch (rest) {
        null => (200, _statements.firstWhere((s) => s['id'] == id)),
        'analytics' => (200, _analytics(id, scale)),
        'insights' => (
          200,
          {
            'statement_id': id,
            'insights': [
              {
                'type': 'category_spike',
                'message': 'Food delivery is up 24% on October - ₹3,520 more, mostly late-night Swiggy orders.',
                'severity': 'WARNING',
              },
              {'type': 'savings', 'message': 'You kept ₹31,866 of what came in - your best month since July.', 'severity': 'POSITIVE'},
              {'type': 'recurring', 'message': '4 subscriptions renew every month, ₹4,196 together.', 'severity': 'INFO'},
            ],
          },
        ),
        'transactions' => (200, _page(_transactions(id, q['category']))),
        'viewed' => (204, null),
        _ => (404, {'detail': 'Not found'}),
      };
    }
    return (404, {'detail': 'Not found'});
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final (status, body) = _route(options);
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
