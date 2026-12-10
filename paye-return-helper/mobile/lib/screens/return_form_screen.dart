import 'dart:async';

import 'package:flutter/material.dart';

import '../models/paye_return.dart';
import '../services/api_service.dart';
import '../utils/validators.dart';
import '../widgets/breakdown_card.dart';

class ReturnFormScreen extends StatefulWidget {
  final ApiService apiService;
  final PayeReturn? existingReturn;

  const ReturnFormScreen({
    super.key,
    required this.apiService,
    this.existingReturn,
  });

  @override
  State<ReturnFormScreen> createState() => _ReturnFormScreenState();
}

class _ReturnFormScreenState extends State<ReturnFormScreen> {
  final _nameController = TextEditingController();
  final _pinController = TextEditingController();
  final _salaryController = TextEditingController();

  int _currentStep = 0;
  int? _draftId;
  late int _selectedYear;
  late int _selectedMonth;

  String? _nameError;
  String? _pinError;
  String? _salaryError;
  String? _bannerError;

  PayeCalculation? _calculation;
  bool _isCalculating = false;
  String? _previewError;
  bool _isSaving = false;
  bool _isSubmitting = false;

  Timer? _previewDebounce;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;

    final existing = widget.existingReturn;
    if (existing != null) {
      _draftId = existing.id;
      _nameController.text = existing.fullName;
      _pinController.text = existing.kraPin;
      if (existing.grossSalary != null) {
        _salaryController.text = existing.grossSalary!;
      }
      _calculation = existing.calculation;

      final parts = existing.month.split('-');
      if (parts.length == 2) {
        _selectedYear = int.tryParse(parts[0]) ?? _selectedYear;
        _selectedMonth = int.tryParse(parts[1]) ?? _selectedMonth;
      }
    }
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _nameController.dispose();
    _pinController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  String get _formattedMonth {
    final monthStr = _selectedMonth.toString().padLeft(2, '0');
    return '$_selectedYear-$monthStr';
  }

  bool get _isBusy => _isSaving || _isSubmitting;

  bool _validateStep1() {
    final nameErr = validateFullName(_nameController.text);
    final pinErr = validateKraPin(_pinController.text);
    setState(() {
      _nameError = nameErr;
      _pinError = pinErr;
      _bannerError = null;
    });
    return nameErr == null && pinErr == null;
  }

  bool _validateStep2({required bool salaryRequired}) {
    final salaryErr = validateGrossSalary(
      _salaryController.text,
      required: salaryRequired,
    );
    setState(() {
      _salaryError = salaryErr;
      _bannerError = null;
    });
    return salaryErr == null;
  }

  void _onSalaryChanged(String value) {
    final error = validateGrossSalary(value, required: false);
    setState(() {
      _salaryError = error;
      _previewError = null;
    });

    _previewDebounce?.cancel();
    final cleaned = cleanSalaryInput(value);
    if (cleaned.isEmpty || error != null) {
      setState(() {
        _calculation = null;
        _isCalculating = false;
      });
      return;
    }

    _previewDebounce = Timer(const Duration(milliseconds: 400), () {
      _fetchCalculation(cleaned, showBannerOnError: false);
    });
  }

  Future<bool> _fetchCalculation(
    String cleanedSalary, {
    required bool showBannerOnError,
  }) async {
    setState(() {
      _isCalculating = true;
      _previewError = null;
      if (showBannerOnError) {
        _bannerError = null;
      }
    });

    try {
      final result = await widget.apiService.calculatePaye(cleanedSalary);
      if (!mounted) return false;
      setState(() {
        _calculation = result;
        _isCalculating = false;
      });
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      setState(() {
        _isCalculating = false;
        _calculation = null;
        if (showBannerOnError) {
          _bannerError = e.message;
        } else {
          _previewError = e.message;
        }
      });
      return false;
    }
  }

  Future<void> _goToStep2() async {
    if (!_validateStep1()) return;
    setState(() => _currentStep = 1);

    final cleaned = cleanSalaryInput(_salaryController.text);
    if (cleaned.isNotEmpty && _calculation == null) {
      await _fetchCalculation(cleaned, showBannerOnError: false);
    }
  }

  Future<void> _goToStep3() async {
    if (!_validateStep1()) {
      setState(() => _currentStep = 0);
      return;
    }
    if (!_validateStep2(salaryRequired: true)) return;

    final cleaned = cleanSalaryInput(_salaryController.text);
    final ok = await _fetchCalculation(cleaned, showBannerOnError: true);
    if (ok && mounted) {
      setState(() => _currentStep = 2);
    }
  }

  Future<PayeReturn?> _saveDraftRequest() async {
    final cleanedSalary = cleanSalaryInput(_salaryController.text);
    final salaryToSend = cleanedSalary.isEmpty ? null : cleanedSalary;

    if (_draftId == null) {
      return widget.apiService.createReturn(
        fullName: _nameController.text,
        kraPin: _pinController.text,
        month: _formattedMonth,
        grossSalary: salaryToSend,
      );
    }

    return widget.apiService.updateReturn(
      _draftId!,
      fullName: _nameController.text,
      kraPin: _pinController.text,
      month: _formattedMonth,
      grossSalary: salaryToSend,
    );
  }

  Future<void> _handleSaveDraft() async {
    if (!_validateStep1()) {
      setState(() => _currentStep = 0);
      return;
    }
    if (!_validateStep2(salaryRequired: false)) {
      setState(() => _currentStep = 1);
      return;
    }

    setState(() {
      _isSaving = true;
      _bannerError = null;
    });

    try {
      final saved = await _saveDraftRequest();
      if (!mounted || saved == null) return;
      setState(() {
        _draftId = saved.id;
        _calculation = saved.calculation ?? _calculation;
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft saved.')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _bannerError = e.message;
        _nameError = e.fieldErrors['full_name'] ?? _nameError;
        _pinError = e.fieldErrors['kra_pin'] ?? _pinError;
        _salaryError = e.fieldErrors['gross_salary'] ?? _salaryError;
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (!_validateStep1()) {
      setState(() => _currentStep = 0);
      return;
    }
    if (!_validateStep2(salaryRequired: true)) {
      setState(() => _currentStep = 1);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit PAYE Return?'),
        content: const Text(
          'Once submitted, this return becomes read-only and cannot be edited or deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _bannerError = null;
    });

    try {
      final savedDraft = await _saveDraftRequest();
      if (savedDraft == null) return;
      _draftId = savedDraft.id;
      await widget.apiService.submitReturn(savedDraft.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Return submitted successfully.')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _bannerError = e.message;
      });
    }
  }

  Future<void> _handleDeleteDraft() async {
    if (_draftId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Draft?'),
        content: const Text('This draft return will be permanently removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isSaving = true;
      _bannerError = null;
    });

    try {
      await widget.apiService.deleteReturn(_draftId!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft deleted.')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _bannerError = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingReturn != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Draft Return' : 'New PAYE Return'),
        actions: [
          if (_draftId != null)
            IconButton(
              onPressed: _isBusy ? null : _handleDeleteDraft,
              tooltip: 'Delete Draft',
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StepHeader(currentStep: _currentStep),
            const SizedBox(height: 16),
            if (_bannerError != null) ...[
              _ErrorBanner(message: _bannerError!),
              const SizedBox(height: 16),
            ],
            if (_currentStep == 0) _buildStep1(),
            if (_currentStep == 1) _buildStep2(),
            if (_currentStep == 2) _buildStep3(),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1() {
    final currentYear = DateTime.now().year;
    final years = List<int>.generate(7, (i) => currentYear - 2 + i);
    if (!years.contains(_selectedYear)) {
      years.add(_selectedYear);
      years.sort();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Step 1: Taxpayer Details',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('fullNameField'),
          controller: _nameController,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Full Name',
            hintText: 'e.g. Amina Wanjiku',
            border: const OutlineInputBorder(),
            errorText: _nameError,
            errorMaxLines: 3,
          ),
          onChanged: (value) {
            if (_nameError != null) {
              setState(() => _nameError = validateFullName(value));
            }
          },
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('kraPinField'),
          controller: _pinController,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
          maxLength: 11,
          decoration: InputDecoration(
            labelText: 'KRA PIN',
            hintText: 'A123456789B',
            helperText: 'Format: A or P, 9 digits, then 1 capital letter',
            helperMaxLines: 2,
            border: const OutlineInputBorder(),
            errorText: _pinError,
            errorMaxLines: 3,
          ),
          onChanged: (value) {
            setState(() {
              _pinError = value.trim().isEmpty ? null : validateKraPin(value);
            });
          },
        ),
        const SizedBox(height: 16),
        Text('Return Month', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 150,
              child: DropdownButtonFormField<int>(
                value: _selectedMonth,
                decoration: const InputDecoration(
                  labelText: 'Month',
                  border: OutlineInputBorder(),
                ),
                items: List.generate(12, (index) {
                  final monthNum = index + 1;
                  return DropdownMenuItem(
                    value: monthNum,
                    child: Text(monthNames[index]),
                  );
                }),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedMonth = value);
                  }
                },
              ),
            ),
            SizedBox(
              width: 130,
              child: DropdownButtonFormField<int>(
                value: _selectedYear,
                decoration: const InputDecoration(
                  labelText: 'Year',
                  border: OutlineInputBorder(),
                ),
                items: years
                    .map(
                      (year) => DropdownMenuItem(
                        value: year,
                        child: Text(year.toString()),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedYear = value);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.end,
          children: [
            OutlinedButton(
              onPressed: _isBusy ? null : _handleSaveDraft,
              child: Text(_isSaving ? 'Saving...' : 'Save Draft'),
            ),
            FilledButton(
              onPressed: _isBusy ? null : _goToStep2,
              child: const Text('Next: Salary'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Step 2: Monthly Gross Salary',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('grossSalaryField'),
          controller: _salaryController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Monthly Gross Salary',
            prefixText: 'KES ',
            hintText: '85000',
            border: const OutlineInputBorder(),
            errorText: _salaryError,
            errorMaxLines: 3,
          ),
          onChanged: _onSalaryChanged,
        ),
        const SizedBox(height: 16),
        if (_isCalculating)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 12),
                Expanded(child: Text('Calculating PAYE on server...')),
              ],
            ),
          )
        else if (_previewError != null)
          _ErrorBanner(message: 'Live preview unavailable: $_previewError')
        else if (_calculation != null)
          BreakdownCard(
            calculation: _calculation!,
            title: 'Live Server Preview',
          ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.end,
          children: [
            TextButton(
              onPressed: _isBusy ? null : () => setState(() => _currentStep = 0),
              child: const Text('Back'),
            ),
            OutlinedButton(
              onPressed: _isBusy ? null : _handleSaveDraft,
              child: Text(_isSaving ? 'Saving...' : 'Save Draft'),
            ),
            FilledButton(
              onPressed: (_isBusy || _isCalculating) ? null : _goToStep3,
              child: const Text('Next: Summary'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep3() {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Step 3: Review & Submit',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Taxpayer Summary', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Text('Name: ${_nameController.text.trim()}'),
                const SizedBox(height: 4),
                Text('KRA PIN: ${_pinController.text.trim()}'),
                const SizedBox(height: 4),
                Text('Month: ${formatMonthLabel(_formattedMonth)} ($_formattedMonth)'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_calculation != null) BreakdownCard(calculation: _calculation!),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Submitted returns become read-only and cannot be edited or deleted.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSecondaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.end,
          children: [
            TextButton(
              onPressed: _isBusy ? null : () => setState(() => _currentStep = 1),
              child: const Text('Back'),
            ),
            OutlinedButton(
              onPressed: _isBusy ? null : _handleSaveDraft,
              child: Text(_isSaving ? 'Saving...' : 'Save Draft'),
            ),
            FilledButton(
              onPressed: _isBusy ? null : _handleSubmit,
              child: Text(_isSubmitting ? 'Submitting...' : 'Submit Return'),
            ),
          ],
        ),
      ],
    );
  }
}

class _StepHeader extends StatelessWidget {
  final int currentStep;

  const _StepHeader({required this.currentStep});

  @override
  Widget build(BuildContext context) {
    final labels = ['1. Details', '2. Salary', '3. Summary'];
    final theme = Theme.of(context);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(labels.length, (index) {
        final isActive = index == currentStep;
        final isCompleted = index < currentStep;
        final background = isActive
            ? theme.colorScheme.primary
            : isCompleted
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surfaceContainerHighest;
        final foreground = isActive
            ? theme.colorScheme.onPrimary
            : isCompleted
                ? theme.colorScheme.onPrimaryContainer
                : theme.colorScheme.onSurfaceVariant;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            labels[index],
            style: theme.textTheme.labelMedium?.copyWith(
              color: foreground,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        );
      }),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: theme.colorScheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}
