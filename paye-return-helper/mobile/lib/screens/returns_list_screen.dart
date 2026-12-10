import 'dart:async';

import 'package:flutter/material.dart';

import '../models/paye_return.dart';
import '../services/api_service.dart';
import '../utils/validators.dart';
import 'return_detail_screen.dart';
import 'return_form_screen.dart';

class ReturnsListScreen extends StatefulWidget {
  final ApiService apiService;

  const ReturnsListScreen({
    super.key,
    required this.apiService,
  });

  @override
  State<ReturnsListScreen> createState() => _ReturnsListScreenState();
}

class _ReturnsListScreenState extends State<ReturnsListScreen> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  List<PayeReturn> _returns = [];
  String _selectedStatus = 'ALL';
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadReturns();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadReturns() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await widget.apiService.listReturns(
        status: _selectedStatus == 'ALL' ? null : _selectedStatus,
        search: _searchController.text,
      );
      if (!mounted) return;
      setState(() {
        _returns = items;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _loadReturns);
  }

  void _onStatusChanged(String status) {
    if (_selectedStatus == status) return;
    setState(() => _selectedStatus = status);
    _loadReturns();
  }

  Future<void> _openCreateReturn() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReturnFormScreen(apiService: widget.apiService),
      ),
    );
    if (changed == true) {
      _loadReturns();
    }
  }

  Future<void> _openReturn(PayeReturn item) async {
    if (item.isSubmitted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReturnDetailScreen(payeReturn: item),
        ),
      );
      return;
    }

    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReturnFormScreen(
          apiService: widget.apiService,
          existingReturn: item,
        ),
      ),
    );
    if (changed == true) {
      _loadReturns();
    }
  }

  bool get _hasActiveFilters =>
      _selectedStatus != 'ALL' || _searchController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PAYE Returns'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadReturns,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateReturn,
        icon: const Icon(Icons.add),
        label: const Text('New Return'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name or KRA PIN',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              _loadReturns();
                            },
                            icon: const Icon(Icons.clear),
                          )
                        : null,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: _onSearchChanged,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _selectedStatus == 'ALL',
                      onSelected: (_) => _onStatusChanged('ALL'),
                    ),
                    ChoiceChip(
                      label: const Text('Draft'),
                      selected: _selectedStatus == 'DRAFT',
                      onSelected: (_) => _onStatusChanged('DRAFT'),
                    ),
                    ChoiceChip(
                      label: const Text('Submitted'),
                      selected: _selectedStatus == 'SUBMITTED',
                      onSelected: (_) => _onStatusChanged('SUBMITTED'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Loading returns...'),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off,
                size: 48,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadReturns,
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_returns.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 48,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                _hasActiveFilters
                    ? 'No returns match your current filter.'
                    : 'No PAYE returns yet.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                _hasActiveFilters
                    ? 'Try clearing your search or switching status filters.'
                    : 'Tap "New Return" to calculate and save your first monthly PAYE return.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (_hasActiveFilters)
                OutlinedButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _selectedStatus = 'ALL');
                    _loadReturns();
                  },
                  child: const Text('Clear Filters'),
                )
              else
                FilledButton(
                  onPressed: _openCreateReturn,
                  child: const Text('Create Return'),
                ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadReturns,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        itemCount: _returns.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = _returns[index];
          return _ReturnListCard(
            item: item,
            onTap: () => _openReturn(item),
          );
        },
      ),
    );
  }
}

class _ReturnListCard extends StatelessWidget {
  final PayeReturn item;
  final VoidCallback onTap;

  const _ReturnListCard({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSubmitted = item.isSubmitted;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    item.fullName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSubmitted
                          ? Colors.green.shade100
                          : Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isSubmitted ? 'Submitted' : 'Draft',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isSubmitted
                            ? Colors.green.shade900
                            : Colors.amber.shade900,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${formatMonthLabel(item.month)}  •  PIN: ${item.kraPin}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'PAYE Due: ${formatKes(item.paye)}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
