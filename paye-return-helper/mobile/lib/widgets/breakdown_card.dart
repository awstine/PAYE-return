import 'package:flutter/material.dart';

import '../models/paye_return.dart';
import '../utils/validators.dart';

class BreakdownCard extends StatelessWidget {
  final PayeCalculation calculation;
  final String title;

  const BreakdownCard({
    super.key,
    required this.calculation,
    this.title = 'PAYE Breakdown',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final useStackedRows = MediaQuery.textScalerOf(context).scale(14) > 20;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            _BreakdownRow(
              label: 'Gross Salary',
              value: formatKes(calculation.grossSalary),
              stacked: useStackedRows,
            ),
            const Divider(height: 20),
            _BreakdownRow(
              label: 'NSSF (Employee)',
              value: '- ${formatKes(calculation.nssf)}',
              stacked: useStackedRows,
            ),
            const SizedBox(height: 8),
            _BreakdownRow(
              label: 'SHIF',
              value: '- ${formatKes(calculation.shif)}',
              stacked: useStackedRows,
            ),
            const SizedBox(height: 8),
            _BreakdownRow(
              label: 'Housing Levy',
              value: '- ${formatKes(calculation.housingLevy)}',
              stacked: useStackedRows,
            ),
            const Divider(height: 20),
            _BreakdownRow(
              label: 'Taxable Pay',
              value: formatKes(calculation.taxablePay),
              stacked: useStackedRows,
              bold: true,
            ),
            const SizedBox(height: 8),
            _BreakdownRow(
              label: 'Tax Before Relief',
              value: formatKes(calculation.taxBeforeRelief),
              stacked: useStackedRows,
            ),
            const SizedBox(height: 8),
            _BreakdownRow(
              label: 'Personal Relief',
              value: '- ${formatKes(calculation.personalRelief)}',
              stacked: useStackedRows,
            ),
            const Divider(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: _BreakdownRow(
                label: 'PAYE Due',
                value: formatKes(calculation.paye),
                stacked: useStackedRows,
                bold: true,
                textColor: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String label;
  final String value;
  final bool stacked;
  final bool bold;
  final Color? textColor;

  const _BreakdownRow({
    required this.label,
    required this.value,
    required this.stacked,
    this.bold = false,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final baseStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          color: textColor,
        );

    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: baseStyle),
          const SizedBox(height: 2),
          Text(
            value,
            style: baseStyle?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Text(label, style: baseStyle),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 2,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: baseStyle,
          ),
        ),
      ],
    );
  }
}
