import '../models/stats.dart';
import '../services/api_client.dart';

/// Statistics for the charts. Errors surface as `ApiException`.
abstract class StatsRepository {
  /// `GET /stats/monthly?months=N` (1–12): oldest first.
  Future<MonthlyStats> monthly({int months = 6});

  /// `GET /stats/by-jar?month=YYYY-MM`; without [month] the server uses the
  /// current month.
  Future<SpendByJar> byJar({String? month});
}

class ApiStatsRepository implements StatsRepository {
  ApiStatsRepository(this._api);

  final ApiClient _api;

  @override
  Future<MonthlyStats> monthly({int months = 6}) async {
    final json = await _api.get('/stats/monthly?months=$months');
    return MonthlyStats.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<SpendByJar> byJar({String? month}) async {
    final query = month == null
        ? ''
        : '?month=${Uri.encodeQueryComponent(month)}';
    final json = await _api.get('/stats/by-jar$query');
    return SpendByJar.fromMap(json as Map<String, dynamic>);
  }
}
