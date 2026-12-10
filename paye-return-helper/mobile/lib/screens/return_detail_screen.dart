import 'package:flutter/material.dart';

import '../models/paye_return.dart';
import '../utils/validators.dart';
import '../widgets/breakdown_card.dart';

class ReturnDetailScreen extends StatelessWidget {
  final PayeReturn payeReturn;

  const ReturnDetailScreen({
    super.key,
    required this.payeReturn,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calculation = payeReturn.calculation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submitted Return'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                border: Border.all(color: Colors.green.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline, color: Colors.green.shade800),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Submitted (Read-Only)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: Colors.green.shade900,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'This return has been submitted and can no longer be edited or deleted.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.green.shade900,
                          ),
                        ),
                        if (payeReturn.submittedAt != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Submitted at: ${payeReturn.submittedAt}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.green.shade800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Taxpayer Details', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    _DetailItem(label: 'Full Name', value: payeReturn.fullName),
                    const SizedBox(height: 8),
                    _DetailItem(label: 'KRA PIN', value: payeReturn.kraPin),
                    const SizedBox(height: 8),
                    _DetailItem(
                      label: 'Return Month',
                      value:
                          '${formatMonthLabel(payeReturn.month)} (${payeReturn.month})',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (calculation != null)
              BreakdownCard(calculation: calculation)
            else
              const Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Calculation breakdown unavailable.'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  final String label;
  final String value;

  const _DetailItem({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
