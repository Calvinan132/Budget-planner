import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/expense_categories.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/daily_expense_model.dart';
import '../controllers/report_controller.dart';

class StatisticsChartCard extends StatelessWidget {
  final List<DailyExpenseModel> history;
  final StatsPeriod period;
  final StatsChartType chartType;
  final DateTime anchorDate;
  final String? selectedCategoryId;
  final String periodLabel;

  const StatisticsChartCard({
    super.key,
    required this.history,
    required this.period,
    required this.chartType,
    required this.anchorDate,
    required this.selectedCategoryId,
    required this.periodLabel,
  });

  @override
  Widget build(BuildContext context) {
    final buckets = buildTimeBuckets(
      history,
      period: period,
      anchorDate: anchorDate,
      categoryId: selectedCategoryId,
    );
    final pieSlices = buildPieSlices(history, categoryId: selectedCategoryId);
    final totalAmount = buckets.fold<double>(0.0, (sum, b) => sum + b.amount);
    final categoryLabel = selectedCategoryId == null
        ? 'Tất cả chi tiêu'
        : ExpenseCategory.fromId(selectedCategoryId).name;
    final accentColor = selectedCategoryId == null
        ? AppColors.primary
        : ExpenseCategory.fromId(selectedCategoryId).color;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.borderCol, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$categoryLabel • $periodLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium(
                        color: context.textSecondary,
                      ).copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      CurrencyFormatter.formatVND(totalAmount),
                      style: AppTextStyles.headingMedium(
                        color: context.textPrimary,
                      ).copyWith(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Phóng to biểu đồ',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FullscreenStatisticsChartPage(
                        title: '$categoryLabel • $periodLabel',
                        totalAmount: totalAmount,
                        chartType: chartType,
                        period: period,
                        buckets: buckets,
                        pieSlices: pieSlices,
                        accentColor: accentColor,
                      ),
                    ),
                  );
                },
                icon: Icon(
                  Icons.open_in_full_rounded,
                  color: context.brandText,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (totalAmount <= 0)
            _EmptyChartState(periodLabel: periodLabel)
          else ...[
            SizedBox(
              height: chartType == StatsChartType.pie ? 240 : 260,
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 3.5,
                boundaryMargin: const EdgeInsets.all(24),
                child: _StatisticsChartCanvas(
                  chartType: chartType,
                  period: period,
                  buckets: buckets,
                  pieSlices: pieSlices,
                  accentColor: accentColor,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.pinch_rounded,
                  size: 14,
                  color: context.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Chụm 2 ngón để phóng to hoặc bấm nút mở rộng góc phải',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            if (chartType == StatsChartType.pie && pieSlices.isNotEmpty) ...[
              const SizedBox(height: 14),
              _PieLegend(slices: pieSlices),
            ],
          ],
        ],
      ),
    );
  }
}

class FullscreenStatisticsChartPage extends StatefulWidget {
  final String title;
  final double totalAmount;
  final StatsChartType chartType;
  final StatsPeriod period;
  final List<StatsBucket> buckets;
  final List<PieSliceData> pieSlices;
  final Color accentColor;

  const FullscreenStatisticsChartPage({
    super.key,
    required this.title,
    required this.totalAmount,
    required this.chartType,
    required this.period,
    required this.buckets,
    required this.pieSlices,
    required this.accentColor,
  });

  @override
  State<FullscreenStatisticsChartPage> createState() =>
      _FullscreenStatisticsChartPageState();
}

class _FullscreenStatisticsChartPageState
    extends State<FullscreenStatisticsChartPage> {
  final TransformationController _transformController =
      TransformationController();

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: AppTextStyles.headingSmall(color: context.textPrimary)
                  .copyWith(fontSize: 15),
            ),
            Text(
              'Tổng: ${CurrencyFormatter.formatVND(widget.totalAmount)}',
              style: TextStyle(fontSize: 12, color: context.textSecondary),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Đặt lại thu phóng',
            onPressed: _resetZoom,
            icon: Icon(Icons.zoom_out_map_rounded, color: context.brandText),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: context.borderCol, width: 0.8),
                  ),
                  child: InteractiveViewer(
                    transformationController: _transformController,
                    minScale: 1.0,
                    maxScale: 4.5,
                    boundaryMargin: const EdgeInsets.all(40),
                    child: _StatisticsChartCanvas(
                      chartType: widget.chartType,
                      period: widget.period,
                      buckets: widget.buckets,
                      pieSlices: widget.pieSlices,
                      accentColor: widget.accentColor,
                      isFullscreen: true,
                    ),
                  ),
                ),
              ),
              if (widget.chartType == StatsChartType.pie &&
                  widget.pieSlices.isNotEmpty) ...[
                const SizedBox(height: 16),
                _PieLegend(slices: widget.pieSlices),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatisticsChartCanvas extends StatefulWidget {
  final StatsChartType chartType;
  final StatsPeriod period;
  final List<StatsBucket> buckets;
  final List<PieSliceData> pieSlices;
  final Color accentColor;
  final bool isFullscreen;

  const _StatisticsChartCanvas({
    required this.chartType,
    required this.period,
    required this.buckets,
    required this.pieSlices,
    required this.accentColor,
    this.isFullscreen = false,
  });

  @override
  State<_StatisticsChartCanvas> createState() => _StatisticsChartCanvasState();
}

class _StatisticsChartCanvasState extends State<_StatisticsChartCanvas> {
  int _touchedPieIndex = -1;

  double _maxY(List<StatsBucket> buckets) {
    final peak = buckets.fold<double>(0.0, (m, b) => math.max(m, b.amount));
    if (peak <= 0) return 100000;
    return peak * 1.2;
  }

  int _labelStep(int count) {
    if (widget.isFullscreen) {
      return count > 20 ? 2 : 1;
    }
    if (count > 20) return 5;
    if (count > 10) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.chartType) {
      case StatsChartType.bar:
        return _buildBarChart(context);
      case StatsChartType.line:
        return _buildLineChart(context);
      case StatsChartType.pie:
        return _buildPieChart(context);
    }
  }

  Widget _buildBarChart(BuildContext context) {
    final buckets = widget.buckets;
    final maxY = _maxY(buckets);
    final step = _labelStep(buckets.length);
    final barWidth = buckets.length > 20
        ? (widget.isFullscreen ? 10.0 : 6.0)
        : (buckets.length > 10 ? 14.0 : 22.0);

    return Padding(
      padding: const EdgeInsets.only(top: 16, right: 12),
      child: BarChart(
        BarChartData(
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: context.borderCol,
              strokeWidth: 0.8,
              dashArray: [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.primaryDark,
              getTooltipItem: (group, _, rod, __) {
                final idx = group.x.toInt();
                final bucket =
                    (idx >= 0 && idx < buckets.length) ? buckets[idx] : null;
                return BarTooltipItem(
                  '${bucket?.fullLabel ?? ''}\n${CurrencyFormatter.formatVND(rod.toY)}',
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
          titlesData: _axisTitles(context, buckets, step),
          barGroups: List.generate(buckets.length, (i) {
            return BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: buckets[i].amount,
                  width: barWidth,
                  color: widget.accentColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildLineChart(BuildContext context) {
    final buckets = widget.buckets;
    final maxY = _maxY(buckets);
    final step = _labelStep(buckets.length);

    return Padding(
      padding: const EdgeInsets.only(top: 16, right: 16),
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: context.borderCol,
              strokeWidth: 0.8,
              dashArray: [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.primaryDark,
              getTooltipItems: (spots) {
                return spots.map((spot) {
                  final idx = spot.x.toInt();
                  final bucket =
                      (idx >= 0 && idx < buckets.length) ? buckets[idx] : null;
                  return LineTooltipItem(
                    '${bucket?.fullLabel ?? ''}\n${CurrencyFormatter.formatVND(spot.y)}',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  );
                }).toList();
              },
            ),
          ),
          titlesData: _axisTitles(context, buckets, step),
          lineBarsData: [
            LineChartBarData(
              spots: List.generate(
                buckets.length,
                (i) => FlSpot(i.toDouble(), buckets[i].amount),
              ),
              isCurved: true,
              preventCurveOverShooting: true,
              color: widget.accentColor,
              barWidth: 3,
              dotData: FlDotData(
                show: buckets.length <= 14 || widget.isFullscreen,
              ),
              belowBarData: BarAreaData(
                show: true,
                color: widget.accentColor.withValues(alpha: 0.16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPieChart(BuildContext context) {
    final slices = widget.pieSlices;
    final total = slices.fold<double>(0.0, (sum, s) => sum + s.amount);
    if (slices.isEmpty || total <= 0) {
      return const SizedBox.shrink();
    }

    return PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: widget.isFullscreen ? 54 : 38,
        pieTouchData: PieTouchData(
          touchCallback: (event, response) {
            setState(() {
              if (!event.isInterestedForInteractions ||
                  response == null ||
                  response.touchedSection == null) {
                _touchedPieIndex = -1;
                return;
              }
              _touchedPieIndex = response.touchedSection!.touchedSectionIndex;
            });
          },
        ),
        sections: List.generate(slices.length, (i) {
          final slice = slices[i];
          final pct = (slice.amount / total) * 100;
          final isTouched = i == _touchedPieIndex;
          final baseRadius = widget.isFullscreen ? 88.0 : 62.0;
          return PieChartSectionData(
            color: slice.color,
            value: slice.amount,
            radius: isTouched ? baseRadius + 10 : baseRadius,
            title: pct >= 7 ? '${pct.toStringAsFixed(0)}%' : '',
            titleStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          );
        }),
      ),
    );
  }

  FlTitlesData _axisTitles(
    BuildContext context,
    List<StatsBucket> buckets,
    int step,
  ) {
    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 48,
          getTitlesWidget: (value, meta) {
            if (value == meta.max) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                CurrencyFormatter.formatShort(value),
                style: TextStyle(
                  fontSize: 10,
                  color: context.textSecondary,
                ),
                textAlign: TextAlign.right,
              ),
            );
          },
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 28,
          interval: 1,
          getTitlesWidget: (value, _) {
            final idx = value.toInt();
            if (idx < 0 || idx >= buckets.length) {
              return const SizedBox.shrink();
            }
            if (idx % step != 0 && idx != buckets.length - 1) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                buckets[idx].label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: context.textSecondary,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PieLegend extends StatelessWidget {
  final List<PieSliceData> slices;

  const _PieLegend({required this.slices});

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<double>(0.0, (sum, s) => sum + s.amount);
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: slices.map((slice) {
        final pct = total > 0 ? (slice.amount / total * 100) : 0.0;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: context.inputBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: slice.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${slice.label}: ${CurrencyFormatter.formatShort(slice.amount)} (${pct.toStringAsFixed(0)}%)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _EmptyChartState extends StatelessWidget {
  final String periodLabel;

  const _EmptyChartState({required this.periodLabel});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          Icon(
            Icons.bar_chart_rounded,
            size: 42,
            color: context.textSecondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 10),
          Text(
            'Chưa có dữ liệu chi tiêu cho $periodLabel',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium(color: context.textSecondary)
                .copyWith(fontSize: 13),
          ),
        ],
      ),
    );
  }
}
