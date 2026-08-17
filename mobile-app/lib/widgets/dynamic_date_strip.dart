import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DynamicDateStrip extends StatefulWidget {
  final Color primaryColor;
  final DateTime? initialDate;
  final ValueChanged<DateTime>? onDateChanged;
  final bool wrapInCard;

  const DynamicDateStrip({
    super.key,
    required this.primaryColor,
    this.initialDate,
    this.onDateChanged,
    this.wrapInCard = true,
  });

  @override
  State<DynamicDateStrip> createState() => _DynamicDateStripState();
}

class _DynamicDateStripState extends State<DynamicDateStrip> {
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
  }

  @override
  void didUpdateWidget(DynamicDateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialDate != null &&
        !DateUtils.isSameDay(widget.initialDate, oldWidget.initialDate) &&
        !DateUtils.isSameDay(widget.initialDate, _selectedDate)) {
      setState(() {
        _selectedDate = widget.initialDate!;
      });
    }
  }

  List<DateTime> _generateWeekDates(DateTime selectedDate) {
    int weekday = selectedDate.weekday;
    DateTime startOfWeek = selectedDate.subtract(Duration(days: weekday - 1));
    return List.generate(7, (i) => startOfWeek.add(Duration(days: i)));
  }

  void _notifyDateChanged() {
    widget.onDateChanged?.call(_selectedDate);
  }

  void _shiftDay(int direction) {
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: direction));
    });
    _notifyDateChanged();
  }

  @override
  Widget build(BuildContext context) {
    final weekDates = _generateWeekDates(_selectedDate);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _DateStripArrowButton(
              icon: CupertinoIcons.chevron_left,
              onTap: () => _shiftDay(-1),
            ),
            Expanded(
              child: GestureDetector(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    builder: (context, child) {
                      return Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: ColorScheme.light(
                            primary: widget.primaryColor,
                            onPrimary: Colors.white,
                            onSurface: Colors.black,
                          ),
                        ),
                        child: child!,
                      );
                    },
                  );
                  if (picked != null) {
                    setState(() => _selectedDate = picked);
                    _notifyDateChanged();
                  }
                },
                child: Text(
                  DateFormat('MMMM yyyy').format(_selectedDate),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
            _DateStripArrowButton(
              icon: CupertinoIcons.chevron_right,
              onTap: () => _shiftDay(1),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: weekDates.map((date) {
            final isSelected = DateUtils.isSameDay(date, _selectedDate);
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() => _selectedDate = date);
                  _notifyDateChanged();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        DateFormat('EEE').format(date).toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? Colors.black
                              : const Color(0xFF9BA4B5),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.white : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFD1D1D6)
                                : Colors.transparent,
                            width: 1.2,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 14,
                                    offset: const Offset(0, 6),
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: Text(
                            DateFormat('d').format(date),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? widget.primaryColor
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );

    if (!widget.wrapInCard) {
      return content;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: content,
      ),
    );
  }
}

class _DateStripArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _DateStripArrowButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E5EA)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF6F6F73)),
      ),
    );
  }
}
