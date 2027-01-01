part of 'account_dialogs.dart';

void showAccountTypesHelpDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 16, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      actionsAlignment: MainAxisAlignment.center,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.help_outline, color: Color(0xFF38BDF8), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'account_types_info_title'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20, color: Colors.white60),
            splashRadius: 18,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHelpGroupCard(
                title: 'account_types_standard_group'.tr(),
                subtitle: 'account_types_standard_subtitle'.tr(),
                icon: Icons.account_balance_wallet_outlined,
                accentColor: const Color(0xFF38BDF8),
                items: [
                  _AccountTypeHelpItem(
                    badgeLabel: 'account_type_bank'.tr(),
                    badgeColor: const Color(0xFF38BDF8),
                    description: 'account_type_bank_desc'.tr(),
                  ),
                  _AccountTypeHelpItem(
                    badgeLabel: 'account_type_cash'.tr(),
                    badgeColor: const Color(0xFF10B981),
                    description: 'account_type_cash_desc'.tr(),
                  ),
                  _AccountTypeHelpItem(
                    badgeLabel: 'account_type_payment_system'.tr(),
                    badgeColor: const Color(0xFFA78BFA),
                    description: 'account_type_payment_system_desc'.tr(),
                  ),
                ],
                note: 'account_types_standard_note'.tr(),
              ),
              const SizedBox(height: 12),
              _buildHelpGroupCard(
                title: 'account_types_credit_group'.tr(),
                subtitle: 'account_types_credit_subtitle'.tr(),
                icon: Icons.credit_score_outlined,
                accentColor: const Color(0xFFF59E0B),
                items: [
                  _AccountTypeHelpItem(
                    badgeLabel: 'credit_badge'.tr(),
                    badgeColor: const Color(0xFFF59E0B),
                    description: 'account_type_credit_desc'.tr(),
                  ),
                ],
                note: 'account_types_credit_note'.tr(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF334155),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            minimumSize: const Size(130, 44),
          ),
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            'got_it'.tr(),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
      ],
    ),
  );
}

Widget _buildHelpGroupCard({
  required String title,
  required String subtitle,
  required IconData icon,
  required Color accentColor,
  required List<_AccountTypeHelpItem> items,
  required String note,
}) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF0F172A),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: accentColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  children: [
                    TextSpan(
                      text: '  ($subtitle)',
                      style: TextStyle(
                        fontSize: 13.0,
                        fontWeight: FontWeight.normal,
                        color: Colors.white.withValues(alpha: 0.55),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: item.badgeColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: item.badgeColor.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      item.badgeLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: item.badgeColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.description,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: Colors.white.withValues(alpha: 0.92),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accentColor.withValues(alpha: 0.2)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('💡 ', style: TextStyle(fontSize: 14, color: accentColor)),
              Expanded(
                child: Text(
                  note,
                  style: TextStyle(
                    fontSize: 13.0,
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AccountTypeHelpItem {
  final String badgeLabel;
  final Color badgeColor;
  final String description;

  const _AccountTypeHelpItem({
    required this.badgeLabel,
    required this.badgeColor,
    required this.description,
  });
}
