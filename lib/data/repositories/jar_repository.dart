import '../models/jar.dart';
import '../models/money_transaction.dart';
import '../models/sweep_result.dart';
import '../models/transfer_endpoint.dart';
import '../services/api_client.dart';

/// Jars of the signed-in user. Errors surface as `ApiException`
/// (`jar_name_taken`, `jar_not_empty`, `jar_not_found`, `insufficient_balance`,
/// `same_source_target`...).
abstract class JarRepository {
  /// `GET /jars`, ordered.
  Future<List<Jar>> listJars();

  /// `POST /jars`.
  Future<Jar> createJar({
    required String name,
    required String icon,
    required String color,
    bool isSavings = false,
  });

  /// `PATCH /jars/{id}`; only the given fields are sent.
  Future<Jar> updateJar(
    String id, {
    String? name,
    String? icon,
    String? color,
    bool? isSavings,
  });

  /// `DELETE /jars/{id}` (only empty jars).
  Future<void> deleteJar(String id);

  /// `POST /jars/transfers`: wallet ↔ jar or jar → jar.
  Future<MoneyTransaction> transfer({
    required TransferEndpoint from,
    required TransferEndpoint to,
    required int amount,
    String? note,
  });

  /// `POST /jars/sweep`: moves the whole balance of each jar to the wallet.
  Future<SweepResult> sweep(List<String> jarIds);
}

class ApiJarRepository implements JarRepository {
  ApiJarRepository(this._api);

  final ApiClient _api;

  static String _path(String id) => '/jars/${Uri.encodeComponent(id)}';

  @override
  Future<List<Jar>> listJars() async {
    final json = await _api.get('/jars') as List<dynamic>;
    return [for (final item in json) Jar.fromMap(item as Map<String, dynamic>)];
  }

  @override
  Future<Jar> createJar({
    required String name,
    required String icon,
    required String color,
    bool isSavings = false,
  }) async {
    final json = await _api.post(
      '/jars',
      body: {
        'name': name.trim(),
        'icon': icon,
        'color': color,
        'isSavings': isSavings,
      },
    );
    return Jar.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<Jar> updateJar(
    String id, {
    String? name,
    String? icon,
    String? color,
    bool? isSavings,
  }) async {
    final json = await _api.patch(
      _path(id),
      body: {
        if (name != null) 'name': name.trim(),
        'icon': ?icon,
        'color': ?color,
        'isSavings': ?isSavings,
      },
    );
    return Jar.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<void> deleteJar(String id) async {
    await _api.delete(_path(id));
  }

  @override
  Future<MoneyTransaction> transfer({
    required TransferEndpoint from,
    required TransferEndpoint to,
    required int amount,
    String? note,
  }) async {
    final trimmed = note?.trim() ?? '';
    final json = await _api.post(
      '/jars/transfers',
      body: {
        'from': from.toMap(),
        'to': to.toMap(),
        'amount': amount,
        if (trimmed.isNotEmpty) 'note': trimmed,
      },
    );
    return MoneyTransaction.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<SweepResult> sweep(List<String> jarIds) async {
    final json = await _api.post('/jars/sweep', body: {'jarIds': jarIds});
    return SweepResult.fromMap(json as Map<String, dynamic>);
  }
}
