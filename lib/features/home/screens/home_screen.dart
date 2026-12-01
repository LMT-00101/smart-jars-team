// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/strings.dart';
import '../../../shared/widgets/balance_card.dart';
import '../../../shared/widgets/snack.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../auth/providers.dart';
import '../../jars/providers.dart';
import '../../notifications/providers.dart';
import '../../stats/widgets/month_summary_card.dart';
import '../widgets/quick_action_grid.dart';

/// Home: greeting, wallet balance, shortcuts and the "Chuyển tiền" block.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(sessionProvider.notifier).refreshProfile();
    } catch (e) {
      if (context.mounted) showSnack(context, S.errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(sessionProvider).profile;
    final hidden = ref.watch(balanceHiddenProvider);
    final unread = ref.watch(unreadCountProvider);
    final theme = Theme.of(context);

    final quickActions = [
      QuickAction(
        icon: Icons.swap_vert_circle_outlined,
        label: S.actionTopUpWithdraw,
        onTap: () => context.push(Routes.topupWithdraw),
      ),
      QuickAction(
        icon: Icons.send_outlined,
        label: S.actionTransfer,
        onTap: () => context.push(Routes.transfer),
      ),
      QuickAction(
        icon: Icons.qr_code_2,
        label: S.actionReceive,
        onTap: () => context.push(Routes.receive),
      ),
      QuickAction(
        icon: Icons.savings_outlined,
        label: S.actionManageJars,
        onTap: () => context.go(Routes.jars),
      ),
      QuickAction(
        icon: Icons.compare_arrows,
        label: S.actionJarTransfer,
        onTap: () => context.push(Routes.jarTransfer),
      ),
      QuickAction(
        icon: Icons.edit_note,
        label: S.actionRecordExpense,
        onTap: () => context.push(Routes.expense),
      ),
    ];
    final transferActions = [
      QuickAction(
        icon: Icons.account_balance_outlined,
        label: S.actionBankTransfer,
        onTap: () => context.push(Routes.transferTo(toBank: true)),
      ),
      QuickAction(
        icon: Icons.receipt_outlined,
        label: S.actionPayBills,
        onTap: () => showComingSoon(context),
      ),
      QuickAction(
        icon: Icons.phone_android,
        label: S.actionPhoneTopUp,
        onTap: () => context.push(Routes.phoneTopup),
      ),
      QuickAction(
        icon: Icons.groups_outlined,
        label: S.actionGroupFund,
        onTap: () => showComingSoon(context),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(S.tabHome),
        actions: [
          IconButton(
            tooltip: S.search,
            icon: const Icon(Icons.search),
            onPressed: () => context.push(Routes.search),
          ),
          IconButton(
            tooltip: unread == 0
                ? S.notificationsTitle
                : S.unreadNotifications(unread),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => context.push(Routes.notifications),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refresh(context, ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (profile != null) ...[
              Row(
                children: [
                  UserAvatar(profile: profile, radius: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      S.greeting(profile.displayName),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              BalanceCard(
                balance: profile.walletBalance,
                accountNo: profile.accountNo,
                hidden: hidden,
                onToggleHidden: () =>
                    ref.read(balanceHiddenProvider.notifier).toggle(),
              ),
              const MonthSummaryCard(),
            ],
            const SizedBox(height: 16),
            QuickActionGrid(actions: quickActions),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: Text(
                        S.transferSection,
                        style: _sectionStyle(theme),
                      ),
                    ),
                    QuickActionGrid(
                      actions: transferActions,
                      columns: 4,
                      filled: false,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// MD1 subheader: primary color, titleSmall w500.
TextStyle? _sectionStyle(ThemeData theme) => theme.textTheme.titleSmall
    ?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w500);
