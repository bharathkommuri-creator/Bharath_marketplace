import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../theme/app_theme.dart';

enum EventDateFilterOption {
  any,
  thisWeekend,
  next7Days,
  thisMonth,
  custom,
}

class FeedFilterState {
  final EventDateFilterOption dateOption;
  final DateTimeRange? customDateRange;
  final double? maxBudget;

  const FeedFilterState({
    this.dateOption = EventDateFilterOption.any,
    this.customDateRange,
    this.maxBudget,
  });

  bool get hasDateFilter =>
      dateOption != EventDateFilterOption.any &&
      (dateOption != EventDateFilterOption.custom || customDateRange != null);

  bool get hasBudgetFilter => maxBudget != null && maxBudget! > 0;

  int get activeCount => (hasDateFilter ? 1 : 0) + (hasBudgetFilter ? 1 : 0);

  String? get dateChipLabel {
    if (!hasDateFilter) return null;
    switch (dateOption) {
      case EventDateFilterOption.any:
        return null;
      case EventDateFilterOption.thisWeekend:
        return 'This Weekend';
      case EventDateFilterOption.next7Days:
        return 'Next 7 Days';
      case EventDateFilterOption.thisMonth:
        return 'This Month';
      case EventDateFilterOption.custom:
        final range = customDateRange!;
        final fmt = DateFormat('MMM dd');
        return '${fmt.format(range.start)} – ${fmt.format(range.end)}';
    }
  }

  String? get budgetChipLabel {
    if (!hasBudgetFilter) return null;
    final inr =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    return 'Under ${inr.format(maxBudget)}';
  }

  bool matchesEventDate(DateTime eventDate, {DateTime? now}) {
    if (!hasDateFilter) return true;
    final refNow = now ?? DateTime.now();
    final today = DateTime(refNow.year, refNow.month, refNow.day);
    final localEvent = eventDate.toLocal();
    final eventDay = DateTime(localEvent.year, localEvent.month, localEvent.day);

    switch (dateOption) {
      case EventDateFilterOption.any:
        return true;
      case EventDateFilterOption.thisWeekend:
        // Upcoming Saturday–Sunday (or current Sat/Sun if already weekend)
        final daysUntilSaturday = (DateTime.saturday - today.weekday + 7) % 7;
        final saturday = today.weekday == DateTime.sunday
            ? today.subtract(const Duration(days: 1))
            : today.add(Duration(days: daysUntilSaturday));
        final sunday = saturday.add(const Duration(days: 1));
        final start = saturday.isBefore(today) ? today : saturday;
        return !eventDay.isBefore(start) && !eventDay.isAfter(sunday);
      case EventDateFilterOption.next7Days:
        final end = today.add(const Duration(days: 7));
        return !eventDay.isBefore(today) && !eventDay.isAfter(end);
      case EventDateFilterOption.thisMonth:
        final endOfMonth = DateTime(today.year, today.month + 1, 0);
        return !eventDay.isBefore(today) && !eventDay.isAfter(endOfMonth);
      case EventDateFilterOption.custom:
        final range = customDateRange!;
        final start = DateTime(
          range.start.year,
          range.start.month,
          range.start.day,
        );
        final end = DateTime(
          range.end.year,
          range.end.month,
          range.end.day,
        );
        return !eventDay.isBefore(start) && !eventDay.isAfter(end);
    }
  }

  bool matchesBudget(double resalePrice) {
    if (!hasBudgetFilter) return true;
    return resalePrice <= maxBudget!;
  }

  FeedFilterState copyWith({
    EventDateFilterOption? dateOption,
    DateTimeRange? customDateRange,
    bool clearCustomRange = false,
    double? maxBudget,
    bool clearBudget = false,
  }) {
    return FeedFilterState(
      dateOption: dateOption ?? this.dateOption,
      customDateRange:
          clearCustomRange ? null : (customDateRange ?? this.customDateRange),
      maxBudget: clearBudget ? null : (maxBudget ?? this.maxBudget),
    );
  }
}

/// Responsive Event Date & Max Budget filter modal.
class FeedFilterModal extends StatefulWidget {
  final FeedFilterState initialState;

  const FeedFilterModal({super.key, required this.initialState});

  static Future<FeedFilterState?> show(
    BuildContext context, {
    required FeedFilterState initialState,
  }) {
    final isDesktop = MediaQuery.of(context).size.width >= 600;
    if (isDesktop) {
      return showDialog<FeedFilterState>(
        context: context,
        builder: (_) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: FeedFilterModal(initialState: initialState),
          ),
        ),
      );
    }

    return showModalBottomSheet<FeedFilterState>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: FeedFilterModal(initialState: initialState),
      ),
    );
  }

  @override
  State<FeedFilterModal> createState() => _FeedFilterModalState();
}

class _FeedFilterModalState extends State<FeedFilterModal> {
  static const List<double> _budgetPresets = [5000, 15000, 30000, 50000];

  late EventDateFilterOption _dateOption;
  DateTimeRange? _customRange;
  double? _maxBudget;
  late final TextEditingController _budgetController;

  @override
  void initState() {
    super.initState();
    _dateOption = widget.initialState.dateOption;
    _customRange = widget.initialState.customDateRange;
    _maxBudget = widget.initialState.maxBudget;
    _budgetController = TextEditingController(
      text: _maxBudget != null ? _maxBudget!.toInt().toString() : '',
    );
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastDate = today.add(const Duration(days: 365));

    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: lastDate,
      initialDateRange: _customRange ??
          DateTimeRange(
            start: today,
            end: today.add(const Duration(days: 7)),
          ),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppTheme.primaryGreen,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: AppTheme.textDark,
          ),
        ),
        child: child!,
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        _dateOption = EventDateFilterOption.custom;
        _customRange = picked;
      });
    }
  }

  void _selectBudgetPreset(double? amount) {
    setState(() {
      _maxBudget = amount;
      _budgetController.text = amount != null ? amount.toInt().toString() : '';
    });
  }

  void _resetFilters() {
    setState(() {
      _dateOption = EventDateFilterOption.any;
      _customRange = null;
      _maxBudget = null;
      _budgetController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSheet = ModalRoute.of(context) is ModalBottomSheetRoute;
    final inr =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final customLabel = _dateOption == EventDateFilterOption.custom &&
            _customRange != null
        ? '${DateFormat('MMM dd').format(_customRange!.start)} – ${DateFormat('MMM dd').format(_customRange!.end)}'
        : 'Custom Dates';

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          isSheet ? 12 : 20,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isSheet)
              Center(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      color: AppTheme.primaryGreen,
                      size: 21,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Filter Deals',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textDark,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 22,
                    color: AppTheme.textMuted,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Section A: Event Date Window
            const Text(
              'EVENT DATE WINDOW',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Color(0xFF64748B),
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildDateChip('Any Date', EventDateFilterOption.any),
                _buildDateChip('This Weekend', EventDateFilterOption.thisWeekend),
                _buildDateChip('Next 7 Days', EventDateFilterOption.next7Days),
                _buildDateChip('This Month', EventDateFilterOption.thisMonth),
                ChoiceChip(
                  label: Text(customLabel),
                  selected: _dateOption == EventDateFilterOption.custom &&
                      _customRange != null,
                  selectedColor: AppTheme.lightMintBg,
                  backgroundColor: const Color(0xFFF8FAFC),
                  side: BorderSide(
                    color: _dateOption == EventDateFilterOption.custom &&
                            _customRange != null
                        ? AppTheme.primaryGreen
                        : const Color(0xFFE2E8F0),
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _dateOption == EventDateFilterOption.custom &&
                            _customRange != null
                        ? AppTheme.darkForest
                        : AppTheme.textDark,
                  ),
                  onSelected: (_) => _pickCustomDateRange(),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Section B: Max Budget (₹)
            const Text(
              'MAX BUDGET (₹)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Color(0xFF64748B),
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Any Budget'),
                  selected: _maxBudget == null,
                  selectedColor: AppTheme.lightMintBg,
                  backgroundColor: const Color(0xFFF8FAFC),
                  side: BorderSide(
                    color: _maxBudget == null
                        ? AppTheme.primaryGreen
                        : const Color(0xFFE2E8F0),
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _maxBudget == null
                        ? AppTheme.darkForest
                        : AppTheme.textDark,
                  ),
                  onSelected: (_) => _selectBudgetPreset(null),
                ),
                ..._budgetPresets.map((amount) {
                  final selected = _maxBudget == amount;
                  return ChoiceChip(
                    label: Text('Under ${inr.format(amount)}'),
                    selected: selected,
                    selectedColor: AppTheme.lightMintBg,
                    backgroundColor: const Color(0xFFF8FAFC),
                    side: BorderSide(
                      color: selected
                          ? AppTheme.primaryGreen
                          : const Color(0xFFE2E8F0),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? AppTheme.darkForest : AppTheme.textDark,
                    ),
                    onSelected: (_) => _selectBudgetPreset(amount),
                  );
                }),
              ],
            ),
            const SizedBox(height: 12),

            TextField(
              key: const Key('custom_max_budget_field'),
              controller: _budgetController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Custom Max Budget (₹)',
                hintText: 'e.g. 10000',
                isDense: true,
                prefixIcon: const Icon(
                  Icons.currency_rupee_rounded,
                  size: 18,
                  color: AppTheme.primaryGreen,
                ),
                suffixIcon: _budgetController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () => _selectBudgetPreset(null),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (val) {
                final parsed = double.tryParse(val.trim());
                setState(() {
                  _maxBudget = (parsed != null && parsed > 0) ? parsed : null;
                });
              },
            ),
            const SizedBox(height: 20),

            // Bottom action bar
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('reset_filters_button'),
                    onPressed: _resetFilters,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.textMuted,
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Reset',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    key: const Key('apply_filters_button'),
                    onPressed: () {
                      final resolvedDateOption =
                          _dateOption == EventDateFilterOption.custom &&
                                  _customRange == null
                              ? EventDateFilterOption.any
                              : _dateOption;
                      Navigator.pop(
                        context,
                        FeedFilterState(
                          dateOption: resolvedDateOption,
                          customDateRange: _customRange,
                          maxBudget: _maxBudget,
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Apply Filters',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateChip(String label, EventDateFilterOption option) {
    final selected = _dateOption == option;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppTheme.lightMintBg,
      backgroundColor: const Color(0xFFF8FAFC),
      side: BorderSide(
        color: selected ? AppTheme.primaryGreen : const Color(0xFFE2E8F0),
      ),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: selected ? AppTheme.darkForest : AppTheme.textDark,
      ),
      onSelected: (_) {
        setState(() {
          _dateOption = option;
          if (option != EventDateFilterOption.custom) {
            _customRange = null;
          }
        });
      },
    );
  }
}
