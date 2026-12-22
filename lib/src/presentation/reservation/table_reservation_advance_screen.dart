import 'package:customer_core/customer_core.dart';
import 'package:customer_core/src/application/table/table_provider.dart';
import 'package:customer_core/src/core/theme/custom_text_styles.dart';
import 'package:customer_core/src/core/utils/alert_dialogs.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class TableReservationAdvanceScreen extends StatefulWidget {
  const TableReservationAdvanceScreen({
    required this.reservationTime,
    super.key,
  });

  final TimeOfDay reservationTime;

  @override
  State<TableReservationAdvanceScreen> createState() =>
      _TableReservationAdvanceScreenState();
}

class _TableReservationAdvanceScreenState
    extends State<TableReservationAdvanceScreen> {
  bool _isPaying = false;

  Future<void> _pay() async {
    final provider = context.read<TableProvider>();
    if (provider.reservationFormKey.currentState?.saveAndValidate() != true) {
      return;
    }

    setState(() => _isPaying = true);
    try {
      final booked = await provider.payAdvanceAndReserve(
        reservationTime: widget.reservationTime,
      );
      if (!mounted) return;
      if (booked) {
        provider.clearValues();
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _isPaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TableProvider>();
    final settings = provider.reservationSettings;
    final values = provider.reservationFormKey.currentState?.value ?? {};
    final date = provider.reservationDate;
    final amount = provider.advanceAmount;
    final country = AppConfig.instance.country;
    final amountText =
        '${country.symbol} ${amount.toStringAsFixed(country.decimalPlaces)}';
    final minimumText = settings?.minAdvanceFormatted;
    final theme = Theme.of(context);
    final styles = context.customTextTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Reservation advance',
          style: styles.text20W600.copyWith(color: styles.color),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.dividerColor.withOpacity(0.4)),
            ),
            child: Column(
              children: [
                _DetailRow(label: 'Name', value: '${values['name'] ?? '—'}'),
                _DetailRow(
                  label: 'Date',
                  value: '${date.day}/${date.month}/${date.year}',
                ),
                _DetailRow(label: 'Email', value: '${values['email'] ?? '—'}'),
                _DetailRow(
                  label: 'Time',
                  value: widget.reservationTime.format(context),
                ),
                _DetailRow(label: 'Phone', value: '${values['phone'] ?? '—'}'),
                _DetailRow(
                  label: 'Party size',
                  value: '${provider.totalChair}',
                ),
                if (provider.requiresChairMinimum &&
                    minimumText != null &&
                    minimumText.isNotEmpty)
                  _DetailRow(label: 'Minimum advance', value: minimumText),
                const Divider(height: 28),
                _DetailRow(
                  label: 'Advance amount',
                  value: amountText,
                  emphasize: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed:
                _isPaying ||
                    provider.isCreatingPaymentIntent ||
                    provider.isConfirmingReservation
                ? null
                : _pay,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              backgroundColor: Theme.of(context).colorScheme.primary,
              disabledBackgroundColor: Theme.of(context)
                  .colorScheme
                  .primary, // color while loading
            ),
            child:
                _isPaying ||
                    provider.isCreatingPaymentIntent ||
                    provider.isConfirmingReservation
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white, // spinner color
                    ),
                  )
                : Text('Pay $amountText'),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final styles = context.customTextTheme;
    final color = emphasize
        ? Theme.of(context).colorScheme.primary
        : styles.color;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: styles.text14W500.copyWith(
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: styles.text14W600.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
