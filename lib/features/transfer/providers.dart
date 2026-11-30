import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/account_info.dart';
import '../../data/providers.dart';

/// Owner of a Smart Jars account number (`GET /accounts/{accountNo}`), shown
/// as soon as the 10 digits are typed. `account_not_found` when unknown.
final recipientProvider = FutureProvider.autoDispose
    .family<AccountInfo, String>(
      (ref, accountNo) =>
          ref.watch(userRepositoryProvider).lookupAccount(accountNo),
    );
